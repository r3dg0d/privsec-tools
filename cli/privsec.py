#!/usr/bin/env python3
"""privsec — one entry point for the PRIV/SEC toolkit.

    privsec <tool> [args...]     run a tool (short or full name)
    privsec list                 tools, where they are, their versions
    privsec doctor               installation check (privsec.report/v1 with --json)
    privsec status               latest summary from each installed widget
    privsec refresh              ask the passive widgets to re-read their tool
    privsec open [tool|center]   open a widget panel in iNiR

This command is deliberately passive: it never runs an audit, never contacts
the network and never calls anything that could raise a polkit or sudo
prompt. `list`/`doctor` only run `<tool> --version`; `status` only asks the
running shell for what the widgets already know.
"""
from __future__ import annotations

import datetime as _dt
import json
import os
import shutil
import subprocess
import sys
import time

VERSION = "0.1.0"

# short name, executable, widget id, iNiR IPC target, description
TOOLS = [
    ("vpn", "mullvadctl", "privsec-vpn", "privsecVpn", "Mullvad VPN companion and privacy session"),
    ("dns", "dnscheck", "privsec-dns", "privsecDns", "DNS resolver and leak inspection"),
    ("net", "netidentity", "privsec-net", "privsecNet", "Local network identity overview"),
    ("mac", "macrandom", "privsec-mac", "privsecMac", "MAC address randomisation"),
    ("browser", "browserprivacy", "privsec-browser", "privsecBrowser", "Browser profile privacy audit"),
    ("shred", "fileshred", "privsec-shred", "privsecShred", "Careful file deletion"),
    ("meta", "metaclean", "privsec-meta", "privsecMeta", "File metadata inspection and removal"),
    ("opsec", "opsec-check", "privsec-opsec", "privsecOpsec", "Aggregated OPSEC audit"),
    ("character", "fakeperson", "privsec-character", "privsecCharacter", "Synthetic fictional characters and test data"),
    ("voice", "aivoice", "privsec-voice", "privsecVoice", "Local text to speech and voice cloning"),
]
CENTER = ("center", None, "privsec-center", "privsecCenter", "PrivSec Control Center")
COMMANDS = ("list", "doctor", "status", "refresh", "open", "help", "version")
# Widgets whose refresh() only re-runs read-only status commands. fileshred and
# metaclean act on files the user picks, so there is nothing to refresh.
REFRESHABLE = ("vpn", "dns", "net", "mac", "browser", "opsec")
# Not refreshed: the character studio's refresh contacts Fake Name Generator for quota, and
# the voice studio has nothing that changes on its own.

EXIT_OK, EXIT_USAGE, EXIT_ATTENTION, EXIT_NOT_FOUND = 0, 2, 3, 127
VERSION_TIMEOUT = 5
IPC_TIMEOUT = 5


def lookup(name: str):
    for t in TOOLS + [CENTER]:
        if name in (t[0], t[1], t[2]):
            return t
    return None


def which(exe: str) -> str | None:
    override = os.environ.get("PRIVSEC_" + exe.upper().replace("-", "_"))
    if override:
        return override if os.access(override, os.X_OK) else None
    return shutil.which(exe)


def qs_binary() -> str | None:
    override = os.environ.get("PRIVSEC_QS")
    if override:
        return override if os.access(override, os.X_OK) else None
    data = os.environ.get("XDG_DATA_HOME") or os.path.join(os.path.expanduser("~"), ".local/share")
    runtime = os.path.join(data, "inir/runtime/current/bin/qs")
    return runtime if os.access(runtime, os.X_OK) else shutil.which("qs")


def widget_dir() -> str:
    cfg = os.environ.get("XDG_CONFIG_HOME") or os.path.join(os.path.expanduser("~"), ".config")
    return os.path.join(cfg, "inir/widgets")


def widget_installed(wid: str) -> bool:
    return os.path.isfile(os.path.join(widget_dir(), wid, "widget.json"))


def run(argv: list[str], timeout: int) -> tuple[int | None, str, str]:
    """Run without a terminal on stdin; (None, '', reason) on failure."""
    try:
        p = subprocess.run(argv, stdin=subprocess.DEVNULL, capture_output=True,
                           text=True, timeout=timeout)
        return p.returncode, p.stdout, p.stderr
    except subprocess.TimeoutExpired:
        return None, "", f"timed out after {timeout}s"
    except OSError as e:
        return None, "", str(e)


def tool_version(path: str) -> str | None:
    code, out, _ = run([path, "--version"], VERSION_TIMEOUT)
    if code != 0 or not out.strip():
        return None
    parts = out.strip().splitlines()[0].split()
    return parts[-1] if parts else None


def inventory() -> list[dict]:
    rows = []
    for short, exe, wid, _ipc, desc in TOOLS:
        path = which(exe)
        rows.append({
            "name": exe, "short": short, "description": desc,
            "path": path, "version": tool_version(path) if path else None,
            "widget": wid, "widget_installed": widget_installed(wid),
        })
    return rows


def now() -> str:
    return _dt.datetime.now(_dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def emit(obj) -> None:
    json.dump(obj, sys.stdout, indent=2)
    sys.stdout.write("\n")


# ---------------------------------------------------------------- commands

def cmd_list(as_json: bool) -> int:
    rows = inventory()
    if as_json:
        emit({"kind": "privsec.tools", "version": VERSION, "tools": rows})
        return EXIT_OK
    for r in rows:
        where = f"{r['version'] or 'version unknown'}" if r["path"] else "not installed"
        widget = "widget" if r["widget_installed"] else "no widget"
        print(f"{r['short']:<8} {r['name']:<15} {where:<18} {widget:<10} {r['description']}")
    return EXIT_OK


def cmd_doctor(as_json: bool) -> int:
    started, t0 = now(), time.monotonic()
    rows = inventory()
    qs = qs_binary()
    findings = []
    for r in rows:
        if not r["path"]:
            findings.append({
                "id": f"install.{r['name']}", "check": "tools",
                "title": f"{r['name']} is not on PATH",
                "severity": "configuration_issue", "status": "observed", "confidence": "high",
                "evidence": [{"source": "PATH lookup", "observation": f"{r['name']} not found"}],
            })
        elif not r["version"]:
            findings.append({
                "id": f"version.{r['name']}", "check": "tools",
                "title": f"{r['name']} did not report a version",
                "severity": "attention_recommended", "status": "unverified", "confidence": "medium",
                "evidence": [{"source": f"{r['path']} --version", "observation": "no version output"}],
            })
    widgets = [r for r in rows if r["widget_installed"]]
    if widgets and not qs:
        findings.append({
            "id": "widgets.qs", "check": "widgets",
            "title": "Widgets are installed but the Quickshell runtime (qs) was not found",
            "severity": "attention_recommended", "status": "observed", "confidence": "high",
        })
    for r in rows:
        if r["path"] and not r["widget_installed"]:
            findings.append({
                "id": f"widget.{r['widget']}", "check": "widgets",
                "title": f"No {r['widget']} widget in {widget_dir()}",
                "severity": "informational", "status": "observed", "confidence": "high",
            })
    worst = {f["severity"] for f in findings}
    report = {
        "schema": "privsec.report/v1", "tool": "privsec", "version": VERSION,
        "operation": {"id": f"{started}-{os.getpid()}", "kind": "doctor", "started_at": started,
                      "finished_at": now(), "duration_ms": int((time.monotonic() - t0) * 1000)},
        "state": "succeeded",
        "checks": [
            {"name": "tools", "state": "completed", "duration_ms": 0,
             "findings": sum(f["check"] == "tools" for f in findings)},
            {"name": "widgets", "state": "completed", "duration_ms": 0,
             "findings": sum(f["check"] == "widgets" for f in findings)},
        ],
        "findings": findings,
        "limitations": [
            "Checks installation only: whether each tool is on PATH, reports a version, "
            "and whether its iNiR widget folder exists. It does not audit privacy.",
        ],
    }
    attention = bool(worst & {"configuration_issue", "attention_recommended"})
    if as_json:
        emit(report)
    else:
        for r in rows:
            mark = "ok " if r["path"] and r["version"] else "!! " if not r["path"] else "?  "
            print(f"{mark} {r['name']:<15} {r['version'] or ('missing' if not r['path'] else 'version unknown')}"
                  f"{'' if r['widget_installed'] else '   (no widget)'}")
        print(f"qs runtime: {qs or 'not found'}")
        print("attention needed" if attention else "all tools installed")
    return EXIT_ATTENTION if attention else EXIT_OK


def ipc_call(qs: str, target: str, fn: str) -> tuple[int | None, str, str]:
    return run([qs, "ipc", "-c", "inir", "call", target, fn], IPC_TIMEOUT)


def cmd_status(as_json: bool) -> int:
    qs = qs_binary()
    rows = []
    for short, exe, wid, ipc, _desc in TOOLS:
        row = {"name": exe, "short": short, "widget": wid, "summary": "not_installed", "text": ""}
        if widget_installed(wid):
            if not qs:
                row["summary"] = "unavailable"
                row["text"] = "qs not found"
            else:
                code, out, err = ipc_call(qs, ipc, "status")
                try:
                    data = json.loads(out) if code == 0 else None
                except ValueError:
                    data = None
                if isinstance(data, dict):
                    row["summary"] = str(data.get("summary") or "unknown")
                    row["text"] = str(data.get("text") or "")
                else:
                    row["summary"] = "unavailable"
                    row["text"] = (err.strip().splitlines() or ["shell not reachable"])[-1][:200]
        rows.append(row)
    if as_json:
        emit({"kind": "privsec.status", "version": VERSION, "widgets": rows})
    else:
        for r in rows:
            print(f"{r['short']:<8} {r['summary']:<14} {r['text']}")
    return EXIT_OK


def cmd_refresh(as_json: bool) -> int:
    qs = qs_binary()
    rows = []
    for short, exe, wid, ipc, _desc in TOOLS:
        if short not in REFRESHABLE or not widget_installed(wid):
            continue
        row = {"name": exe, "short": short, "widget": wid, "requested": False, "error": ""}
        if not qs:
            row["error"] = "qs not found"
        else:
            code, _out, err = ipc_call(qs, ipc, "refresh")
            row["requested"] = code == 0
            if code != 0:
                row["error"] = (err.strip().splitlines() or ["shell not reachable"])[-1][:200]
        rows.append(row)
    if as_json:
        emit({"kind": "privsec.refresh", "version": VERSION, "widgets": rows})
    else:
        for r in rows:
            print(f"{r['short']:<8} {'requested' if r['requested'] else 'failed: ' + r['error']}")
    return EXIT_OK if all(r["requested"] for r in rows) else 1


def cmd_open(target: str | None) -> int:
    t = lookup(target or "center")
    if not t:
        print(f"privsec: unknown widget '{target}'", file=sys.stderr)
        return EXIT_USAGE
    if not widget_installed(t[2]):
        print(f"privsec: widget {t[2]} is not installed in {widget_dir()}", file=sys.stderr)
        return EXIT_NOT_FOUND
    qs = qs_binary()
    if not qs:
        print("privsec: Quickshell (qs) not found", file=sys.stderr)
        return EXIT_NOT_FOUND
    code, _out, err = ipc_call(qs, t[3], "open")
    if code != 0:
        print(f"privsec: could not open {t[2]}: {err.strip() or 'shell not reachable'}", file=sys.stderr)
        return 1
    return EXIT_OK


def usage(stream=sys.stdout) -> None:
    print(__doc__.split("\n\n")[1], file=stream)
    print("tools:", file=stream)
    for short, exe, *_rest, desc in TOOLS:
        print(f"  {short:<8} {exe:<15} {desc}", file=stream)
    print("\nglobal flags: --json, --version, --help", file=stream)


def main(argv: list[str]) -> int:
    as_json = False
    while argv and argv[0].startswith("-"):
        flag = argv.pop(0)
        if flag == "--json":
            as_json = True
        elif flag in ("-h", "--help"):
            usage()
            return EXIT_OK
        elif flag in ("-V", "--version"):
            print(f"privsec {VERSION}")
            return EXIT_OK
        else:
            print(f"privsec: unknown flag {flag}", file=sys.stderr)
            return EXIT_USAGE
    if not argv:
        usage(sys.stderr)
        return EXIT_USAGE
    cmd, rest = argv[0], argv[1:]
    if cmd in COMMANDS:
        if cmd == "help":
            usage()
            return EXIT_OK
        if cmd == "version":
            print(f"privsec {VERSION}")
            return EXIT_OK
        if cmd == "open":
            if len(rest) > 1:
                return usage(sys.stderr) or EXIT_USAGE
            return cmd_open(rest[0] if rest else None)
        if rest:
            print(f"privsec {cmd}: takes no arguments", file=sys.stderr)
            return EXIT_USAGE
        return {"list": cmd_list, "doctor": cmd_doctor, "status": cmd_status,
                "refresh": cmd_refresh}[cmd](as_json)
    t = lookup(cmd)
    if not t or t is CENTER:
        print(f"privsec: unknown command or tool '{cmd}' (try: privsec help)", file=sys.stderr)
        return EXIT_USAGE
    path = which(t[1])
    if not path:
        print(f"privsec: {t[1]} is not installed", file=sys.stderr)
        return EXIT_NOT_FOUND
    # A leading --json for privsec is forwarded so `privsec --json dns check` works.
    os.execv(path, [t[1]] + (["--json"] if as_json else []) + rest)


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except KeyboardInterrupt:
        sys.exit(130)
