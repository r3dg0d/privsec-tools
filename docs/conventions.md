# Engineering conventions for the PrivSec suite

Each tool is an independent repository and installs on its own. These
conventions make them behave alike so the `privsec` command, opsec-check and
the Quickshell widgets can rely on them. Where a tool does not yet follow a
rule, its README says so.

## Command line

Every tool accepts these global flags (where they make sense):

| flag | meaning |
|---|---|
| `--help`, `--version` | standard clap output |
| `--json` | machine output on stdout; human text and logs go to stderr |
| `--verbose` / `-v`, `--quiet` / `-q` | log level; never changes JSON |
| `--config PATH` | explicit config file instead of the XDG default |
| `--dry-run` | describe what would change; change nothing, contact nothing new |

`<tool> completions <shell>` prints shell completions.

### Exit codes

| code | meaning |
|---|---|
| 0 | success, nothing needing attention |
| 1 | general error |
| 2 | usage error or required dependency missing |
| 3 | finished, but something needs attention or was refused / not confirmed |
| 4–9 | tool-specific (documented in each README) |
| 130 | interrupted (Ctrl+C) |

Tools document any deviation (some predate this table).

### JSON

Audit-style output uses the [`privsec.report/v1`](schema/privsec-report-v1.md)
envelope. Other structured output carries a `schema_version` integer. Never
print partial JSON: on failure, print a complete error document or nothing.

## Configuration and storage

| what | where | mode |
|---|---|---|
| configuration | `$XDG_CONFIG_HOME/<tool>/` (`~/.config/<tool>/`) | dir 0700 if it holds secrets, files 0600 |
| state (sessions, recovery records, history) | `$XDG_STATE_HOME/<tool>/` | dir 0700, files 0600 |
| data the user would miss (backups, libraries, models) | `$XDG_DATA_HOME/<tool>/` | dir 0700 |
| re-creatable cache | `$XDG_CACHE_HOME/<tool>/` | — |
| runtime sockets/locks | `$XDG_RUNTIME_DIR/<tool>/` | dir 0700 |

- **Atomic writes:** write a randomly named `O_EXCL` temp file in the target
  directory, `fsync`, `rename` over the target, `fsync` the directory.
- **Never follow symlinks** when writing state or user files (`O_NOFOLLOW`,
  `symlink_metadata`), and refuse non-regular files.
- **Versioned records:** every persisted file has `schema_version`. Loaders
  migrate older versions explicitly and refuse newer ones with a clear
  message instead of guessing.
- **Retention:** histories and snapshots have a documented default limit
  (count and/or age) and a config key to change it.
- **Locks:** operations that must not overlap take an exclusive `flock` on a
  file in the state or runtime dir; a crashed holder releases it.
- **Secrets** (API keys) live only in config files with mode 0600 or in an
  environment variable; never in the repository, logs, JSON output or
  command lines visible in `ps`.

## Processes and network

- Subprocesses get an argv array (no shell, no string interpolation), closed
  stdin, a timeout, an output size limit, and are killed and reaped on
  timeout or cancellation.
- **No external network requests without consent.** Passive, local
  inspection is the default. Anything that contacts a third party (public-IP
  echo services, DNS leak test domains, model or API providers) is opt-in,
  disclosed in `--help`/README, configurable, and skipped under `--offline`
  or `--dry-run`. No telemetry.
- No TCP listeners. Local IPC uses Unix sockets in `$XDG_RUNTIME_DIR` or
  D-Bus; background services are systemd user units and event-driven where
  possible.

## Safety and honesty

- Read-only by default. Anything that changes the system (MAC address, VPN
  state, file deletion, metadata removal in place) previews the change and
  requires explicit confirmation (`--yes` for scripts).
- Privileged steps are narrowly scoped (polkit or a documented `sudo`
  command); tools do not run as root as a whole.
- Report what was verified, not what was attempted. A change counts as done
  only after reading back the result.
- Never claim anonymity, untraceability, leak-proofness or guaranteed
  erasure. State the limits in the README and in the output.

## Desktop widgets

Widgets use the shared [PrivSec UI library](../quickshell/README.md): real
backend state through `PsJob`, no placeholder controls or fabricated
metrics, `PsConfirm` for destructive actions, keyboard and screen-reader
support, and no expensive work or polling on the UI thread.

## Repository hygiene

- CI: fmt, clippy `-D warnings`, tests, locked release build, Nix build,
  `cargo audit`, `cargo deny` (licence allow-list in `deny.toml`), weekly
  scheduled run.
- `Cargo.lock` and `flake.lock` are committed.
- README, SECURITY, CONTRIBUTING, CHANGELOG and LICENSE in every repository.
