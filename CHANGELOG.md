# Changelog

## 0.5.1 — 2026-12-22

- fakeperson 0.1.1: GPT Image models work (they failed with "no submit operation in schema") and are priced per request before anything is generated.
- opsec-check 0.3.1: no "vendor MAC" finding for VPN tunnels, and an active NixOS firewall is recognised without root.
- dnscheck 0.2.1: plain DNS inside an active VPN tunnel no longer counts as "mixed" encryption.
- Character Studio: no misleading "1 USD per units" price, and no endless "loading price…" after an error.

## 0.5.0 — 2026-12-22

- Panels can be moved: drag the header, double-click it to return to the corner. Each panel remembers its place (`~/.local/state/privsec/panels/`), stays above all windows including fullscreen ones, and lets clicks beside it through.
- Fix: no widget could be opened (`privsec open …` said "Target not found"), because every widget's iNiR service lacked an import and was not loaded. Affects 0.2.0 to 0.4.0.
- New check: every widget is loaded the way iNiR does it, its panel is opened over IPC in a headless compositor, and one is dragged with real pointer events.
- MAC widget: no warning while no interface is selected.

## 0.4.0 — 2026-12-22

- Add the `privsec-voice` AI Voice Studio widget for `aivoice`: models with confirmed downloads, voices with recorded consent, narration, experimental live voice, performance and settings; 41 harness checks.
- Add `aivoice` v0.1.0 to the package set, `privsec` (`voice`), the Home Manager module and the Control Center.
- Widget tests: longer time limit for slow machines.

## 0.3.0 — 2026-12-09

- Add the `privsec-character` Synthetic Character Studio widget for `fakeperson` (create, library, portrait with estimate and confirmation, settings); 19 harness checks.
- Add `fakeperson` v0.1.0 to the package set, `privsec` (`character`), the Home Manager module and the Control Center.
- Add the shared `PsTextField` component.

## 0.2.0 — 2026-12-09

- Pin every tool input to its release tag (tools v0.2.0, opsec-check v0.3.0).
- Catalog table: current versions, tag-pinned `cargo install` and release binaries; fakeperson and aivoice marked in development; deepfake's current pre-release.
- Add `bench/run.sh` (reproducible, safe benchmarks on generated inputs) and `docs/benchmarks.md`.
- Add the `privsec` command (`list`, `doctor` as a `privsec.report/v1`, `status`, `refresh`, `open`, and dispatch to every tool by short or full name). Passive by design; 11 tests against fakes plus a schema check in `nix flake check`.
- Add the `privsec-center` Control Center widget (one tile per tool with its widget's last status, honest unknown/not-installed states, "Check all" for the read-only widgets, one click to each tool's panel).
- Add `homeManagerModules.default` (`programs.privsec`): selected tools, `privsec`, widgets pinned to tool store paths, Control Center and launcher entries; evaluated by the `hm-module` flake check.
- `PsToolCard` places the status chip under the title on narrow tiles.
- Update the tool inputs in `flake.lock` to their current `main` (opsec-check 0.3.0; serde_json advisory fixes).

- Add the `privsec-opsec` widget (opsec-check ≥ 0.3 dashboard: counts without acknowledged findings, unknown never passed, baseline comparison, acknowledgements with note/expiry, history with baseline selection, audits only on demand).
- Fix the browserprivacy test fake: it returned the whole command line as the `-o` path (`${*##…}` is per-argument in dash); the harness now checks the exact saved path.
- Add the `privsec-meta` widget (metaclean studio: inspect on drop, policy picker, cleaned copies by default, confirmed in-place cleaning with backups, verification results, backup restore with dry-run preview).
- Add the `privsec-shred` widget (fileshred: drag-and-drop staging, read-only preview, typed confirmation bound to the preview token, JSON-lines progress, SIGINT cancel, honest per-file outcomes).
- Widget test runner enables job control so backends do not inherit SIGINT as ignored.
- Add the `privsec-browser` widget (browserprivacy: per-profile setting counts, settings with sources and recommendations, extension access, permission counts without site names, policy/user.js suggestions saved only to a new file in Downloads).
- Add the `privsec-mac` widget (macrandom: interface state, NetworkManager MAC policies, preview-then-confirm runtime and policy changes with read-back results).

- Add the `privsec-net` widget (netidentity, offline-only; event-driven change log via `watch --record`, snapshots and comparison).

- Add the `privsec-dns` widget (dnscheck: links, findings, changes, name-routing lookup, confirmed active checks), the shared `PsFindingsList` component, `tools/gen-widget-shell.py`, per-widget flake packages and `tests/run-all-widgets.sh`.

- Add the `privsec-vpn` iNiR widget (Mullvad state, relays with search/country filter/favorites, findings, history, read-only Mullvad settings, explicit exit verification, confirmed location changes and session restore), `assemble.sh` packaging, `privsec-vpn-widget` flake output, and an offscreen behaviour test against fake backends.

- Add the PrivSec UI Quickshell component library (`quickshell/ui`, 27 components + `Ps` theme singleton bound live to iNiR's Appearance), a component gallery, and QML tests (component loading, `PsJob` outcome semantics) wired into `nix flake check`.
- Add the engineering conventions (`docs/conventions.md`): CLI flags, exit codes, XDG storage and permissions, atomic writes, network consent, safety rules.
- Add the shared `privsec.report/v1` envelope: specification (`docs/schema/privsec-report-v1.md`), JSON Schema, example, and a flake check that validates them.

- Pin the existing Rust tool and Nix inputs in `flake.lock`.
- Check every tool package and installed help entrypoint; add native Linux x86-64/ARM64 CI.
- Expose named apps, including the existing opsec-check audit CLI.
- Document explicit input updates and correct stale catalog release versions.

## 0.1.0 — 2026-09-22

- Initial umbrella indexing all eleven PRIV/SEC CLI tools at v0.1.0.
