"""Tests for the privsec dispatcher. Everything runs against fakes on PATH;
nothing touches the live system."""
import json
import os
import pathlib
import stat
import subprocess
import sys
import tempfile
import unittest

HERE = pathlib.Path(__file__).resolve().parent
CLI = HERE / "privsec.py"
TOOLS = ["mullvadctl", "dnscheck", "netidentity", "macrandom",
         "browserprivacy", "fileshred", "metaclean", "opsec-check", "fakeperson", "aivoice"]

FAKE_TOOL = """#!/bin/sh
echo "$0 $*" >> "$FAKE_DIR/calls"
if [ "$1" = --version ]; then echo "$(basename "$0") 1.2.3"; exit 0; fi
echo "ran $*"
exit 7
"""
FAKE_QS = """#!/bin/sh
echo "qs $*" >> "$FAKE_DIR/calls"
case "$5:$6" in
  privsecDns:status) echo '{"summary":"ok","text":"DNS: 1 resolver"}';;
  privsecOpsec:status) echo '{"summary":"attention","text":"2 issues"}';;
  privsecVpn:status) echo "no such target" >&2; exit 1;;
  *:open) exit 0;;
  *) echo '{"summary":"unknown","text":""}';;
esac
"""


def write_exe(path: pathlib.Path, text: str) -> None:
    path.write_text(text)
    path.chmod(path.stat().st_mode | stat.S_IXUSR)


class PrivsecTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        root = pathlib.Path(self.tmp.name)
        self.bin = root / "bin"
        self.bin.mkdir()
        self.fake = root / "fake"
        self.fake.mkdir()
        self.cfg = root / "cfg"
        self.env = {
            "PATH": f"{self.bin}:/usr/bin:/bin:" + os.environ.get("PATH", ""),
            "FAKE_DIR": str(self.fake),
            "XDG_CONFIG_HOME": str(self.cfg),
            "XDG_DATA_HOME": str(root / "data"),
            "HOME": str(root / "home"),
            "PRIVSEC_QS": str(self.bin / "qs"),
        }
        write_exe(self.bin / "qs", FAKE_QS)

    def tearDown(self):
        self.tmp.cleanup()

    def install(self, *tools, widgets=()):
        for t in tools:
            write_exe(self.bin / t, FAKE_TOOL)
        for w in widgets:
            d = self.cfg / "inir/widgets" / w
            d.mkdir(parents=True)
            (d / "widget.json").write_text("{}")

    def run_cli(self, *args):
        p = subprocess.run([sys.executable, "-I", str(CLI), *args], env=self.env,
                           capture_output=True, text=True, timeout=30)
        return p.returncode, p.stdout, p.stderr

    def calls(self):
        f = self.fake / "calls"
        return f.read_text().splitlines() if f.exists() else []

    def test_list_json_reports_paths_versions_and_widgets(self):
        self.install("dnscheck", widgets=["privsec-dns"])
        code, out, _ = self.run_cli("--json", "list")
        self.assertEqual(code, 0)
        data = json.loads(out)
        rows = {r["name"]: r for r in data["tools"]}
        self.assertEqual(rows["dnscheck"]["version"], "1.2.3")
        self.assertTrue(rows["dnscheck"]["widget_installed"])
        self.assertIsNone(rows["mullvadctl"]["path"])
        self.assertIsNone(rows["mullvadctl"]["version"])
        # Only --version was ever run.
        self.assertTrue(all(c.endswith("--version") for c in self.calls()))

    def test_doctor_missing_tools_is_attention_and_valid_report(self):
        self.install("dnscheck")
        code, out, _ = self.run_cli("--json", "doctor")
        self.assertEqual(code, 3)
        rep = json.loads(out)
        self.assertEqual(rep["schema"], "privsec.report/v1")
        self.assertEqual(rep["tool"], "privsec")
        ids = {f["id"] for f in rep["findings"]}
        self.assertIn("install.mullvadctl", ids)
        self.assertNotIn("install.dnscheck", ids)
        self.assertIn("widget.privsec-dns", ids)

    def test_doctor_all_installed_is_ok(self):
        self.install(*TOOLS, widgets=[f"privsec-{w}" for w in
                                      ["vpn", "dns", "net", "mac", "browser", "shred", "meta", "opsec", "character", "voice"]])
        code, out, _ = self.run_cli("doctor")
        self.assertEqual(code, 0, out)
        self.assertIn("all tools installed", out)

    def test_doctor_widgets_without_runnable_qs_needs_attention(self):
        self.install(*TOOLS, widgets=["privsec-dns"])
        self.env["PRIVSEC_QS"] = str(self.bin / "missing-qs")
        code, out, _ = self.run_cli("--json", "doctor")
        self.assertEqual(code, 3)
        self.assertIn("widgets.qs", {f["id"] for f in json.loads(out)["findings"]})

    def test_doctor_tool_without_version_is_unverified(self):
        write_exe(self.bin / "dnscheck", "#!/bin/sh\nexit 1\n")
        code, out, _ = self.run_cli("--json", "doctor")
        f = {f["id"]: f for f in json.loads(out)["findings"]}
        self.assertEqual(f["version.dnscheck"]["status"], "unverified")
        self.assertEqual(code, 3)

    def test_status_queries_only_installed_widgets(self):
        self.install(widgets=["privsec-dns", "privsec-opsec", "privsec-vpn"])
        code, out, _ = self.run_cli("--json", "status")
        self.assertEqual(code, 0)
        rows = {r["short"]: r for r in json.loads(out)["widgets"]}
        self.assertEqual(rows["dns"]["summary"], "ok")
        self.assertEqual(rows["opsec"]["summary"], "attention")
        self.assertEqual(rows["opsec"]["text"], "2 issues")
        self.assertEqual(rows["vpn"]["summary"], "unavailable")
        self.assertIn("no such target", rows["vpn"]["text"])
        self.assertEqual(rows["net"]["summary"], "not_installed")
        calls = self.calls()
        self.assertEqual(len(calls), 3)
        self.assertTrue(all(" ipc -c inir call " in c and c.endswith(" status") for c in calls))

    def test_status_without_qs_is_unavailable_not_ok(self):
        self.env["PRIVSEC_QS"] = ""
        self.env["PATH"] = f"{self.bin}"
        (self.bin / "qs").unlink()
        self.install(widgets=["privsec-dns"])
        _, out, _ = self.run_cli("--json", "status")
        rows = {r["short"]: r for r in json.loads(out)["widgets"]}
        self.assertEqual(rows["dns"]["summary"], "unavailable")

    def test_refresh_only_passive_installed_widgets(self):
        self.install(widgets=["privsec-dns", "privsec-meta", "privsec-shred", "privsec-opsec"])
        code, out, _ = self.run_cli("--json", "refresh")
        self.assertEqual(code, 0)
        rows = json.loads(out)["widgets"]
        self.assertEqual([r["short"] for r in rows], ["dns", "opsec"])
        self.assertEqual(self.calls(), ["qs ipc -c inir call privsecDns refresh",
                                        "qs ipc -c inir call privsecOpsec refresh"])

    def test_open_defaults_to_center_and_checks_install(self):
        code, _, err = self.run_cli("open")
        self.assertEqual(code, 127)
        self.assertIn("privsec-center", err)
        self.install(widgets=["privsec-center", "privsec-dns"])
        self.assertEqual(self.run_cli("open")[0], 0)
        self.assertEqual(self.run_cli("open", "dns")[0], 0)
        self.assertEqual(self.run_cli("open", "dnscheck")[0], 0)
        self.assertEqual(self.calls(), [
            f"qs ipc -c inir call privsecCenter open",
            f"qs ipc -c inir call privsecDns open",
            f"qs ipc -c inir call privsecDns open",
        ])
        self.assertEqual(self.run_cli("open", "nope")[0], 2)

    def test_dispatch_execs_tool_with_args_and_exit_code(self):
        self.install("opsec-check")
        code, out, _ = self.run_cli("--json", "opsec", "history", "list")
        self.assertEqual(code, 7)
        self.assertEqual(out.strip(), "ran --json history list")
        code, out, _ = self.run_cli("opsec-check", "--", "-x")
        self.assertEqual(out.strip(), "ran -- -x")

    def test_dispatch_missing_tool_and_unknown(self):
        self.assertEqual(self.run_cli("dns")[0], 127)
        self.assertEqual(self.run_cli("frobnicate")[0], 2)
        self.assertEqual(self.run_cli("center")[0], 2)
        self.assertEqual(self.run_cli()[0], 2)
        self.assertEqual(self.run_cli("--bogus")[0], 2)
        self.assertEqual(self.run_cli("list", "extra")[0], 2)

    def test_version_and_help(self):
        self.assertEqual(self.run_cli("--version")[1].strip(), "privsec 0.1.0")
        code, out, _ = self.run_cli("help")
        self.assertEqual(code, 0)
        self.assertIn("opsec-check", out)


if __name__ == "__main__":
    unittest.main()
