# PrivSec iNiR widgets

Each folder is an iNiR custom widget (same layout as `nixos-update-glass`):
`widget.json` manifest, a `*State.qml` singleton (backend state, standalone),
a `*View.qml` (panel content, standalone), and the iNiR-only shell: `*Card`
(sidebar/island pill), `*Service` (theme binding, IPC, lazy panel), `*Panel`
(layer-shell window) and `*Widget` (desktop widget).

| widget | backend | IPC target |
|---|---|---|
| `privsec-vpn` | `mullvadctl` ≥ 0.2, official `mullvad` CLI | `privsecVpn` (`open`, `close`, `toggle`, `refresh`, `status`) |
| `privsec-dns` | `dnscheck` ≥ 0.2 | `privsecDns` (same functions) |
| `privsec-net` | `netidentity` ≥ 0.2 | `privsecNet` (same functions) |
| `privsec-mac` | `macrandom` ≥ 0.2 | `privsecMac` (same functions) |
| `privsec-browser` | `browserprivacy` ≥ 0.2 | `privsecBrowser` (same functions) |
| `privsec-shred` | `fileshred` ≥ 0.2 | `privsecShred` (same functions) |
| `privsec-meta` | `metaclean` ≥ 0.2 | `privsecMeta` (same functions) |
| `privsec-opsec` | `opsec-check` ≥ 0.3 | `privsecOpsec` (same functions) |
| `privsec-center` | `privsec` (this repo) | `privsecCenter` (same functions) |
| `privsec-character` | `fakeperson` ≥ 0.1 | `privsecCharacter` (same functions) |

## Install (manual)

```bash
nix build .#privsec-vpn-widget
ln -s "$(readlink -f result)/share/inir/widgets/privsec-vpn" ~/.config/inir/widgets/privsec-vpn
```

then reload widgets in iNiR. A widget installed this way finds its tool on
`PATH`. The Home Manager module (see the top-level README) installs them
declaratively instead and pins each widget to its tool's store path through
the `@tool@` placeholder in its `*State.qml`.

Open from a keybinding or launcher:

```bash
qs ipc -c inir call privsecVpn toggle
```

## privsec-vpn

- State is event-driven: `mullvadctl --json watch` triggers a refresh on
  every tunnel change. No polling.
- Connect / disconnect / reconnect and relay changes use the official
  `mullvad` CLI. Changing location asks for confirmation first.
- The only external request is **Verify exit**, which the user presses
  explicitly and which is only offered while connected.
- Lockdown, DNS and account settings are shown read-only, never changed.
- A pending privacy-session recovery is surfaced with a confirmed Restore.

![relays](../../docs/screenshots/vpn-relays.png)
![findings](../../docs/screenshots/vpn-findings.png)

## privsec-dns

- Passive data only by default: `dnscheck --json status` when the panel
  opens or on refresh (no DNS queries, no polling).
- Shows resolver manager, configured DoT and DNSSEC (with whether validation
  was actually observed), VPN DNS routing, per-link resolvers, findings,
  recorded configuration changes, and a "which resolver handles this name"
  lookup that uses no network.
- Latency, leak test and DNSSEC verification send queries and run only after
  a confirmation that says who is contacted. A correct-looking configuration
  is never presented as leak-proof.

![links](../../docs/screenshots/dns-links.png)

## privsec-net

- Always `--offline`: the widget never makes netidentity contact public-IP
  services. A public IP is shown only when a saved snapshot verified it;
  otherwise "not checked" with the reason.
- Live updates are event-driven: `netidentity --json watch --record`
  (kernel `ip monitor` events, debounced) refreshes the panel and records
  changes; optional desktop notification per change.
- Interfaces and addresses (redacted by default), egress/gateway, VPN, DNS,
  listening-service summary, findings, change log, labelled snapshots and a
  comparison of the latest two (including VPN before/after observations).
  Sections netidentity could not read are shown as not checked.

![overview](../../docs/screenshots/net-overview.png)

## privsec-mac

- Read-only by default: `macrandom --json list | policy show | history`.
- Every change is previewed with `--dry-run` first: which connections will
  drop, the address change (an example — a fresh address is generated on
  apply), and exactly which commands need CAP_NET_ADMIN or NetworkManager
  /polkit authorisation. Nothing runs until **Apply**; then the same command
  runs with `--yes`.
- Results show what macrandom read back (verified or not); an interrupted or
  unverified change is surfaced with a restore recommendation.
- Runtime changes need CAP_NET_ADMIN: without macrandom's `privilege_helper`
  the result is a clear "permission denied", never a fake success.

![preview](../../docs/screenshots/mac-preview.png)

## privsec-browser

- Read-only: `browserprivacy --json browsers | report | --profile ID audit`.
  Browser and profile selectors; per-profile counts of hardened / default /
  weak / unknown settings and policies in force. `unknown` is never shown as
  a pass.
- Settings are grouped with their source (preference file or policy),
  version notes and the recommended change; extensions are sorted by breadth
  of access with the reasons ("risk" means access, not malice).
- Site permissions are shown as counts only: `--show-sites` is never passed,
  so site names and extension host patterns stay out of the widget.
- **Suggest** previews a Chromium policy file or Firefox `user.js` built by
  `suggest`; **Save to Downloads** writes a new timestamped file with `-o`
  (0600, never overwrites, no `--force`). Nothing is applied to a browser.

![settings](../../docs/screenshots/browser-settings.png)
![extensions](../../docs/screenshots/browser-extensions.png)

## privsec-shred

- Dropping files (or typing a full path) only **stages** them. Directories,
  relative paths and duplicates are never added; at most 256 files.
- Every change to the list or mode runs a read-only preview
  (`fileshred delete --preview-json [--i-understand|--unlink-only] -- FILES`):
  size, filesystem, storage class, plan, blocked reasons, limitations, and
  the medium / encryption / copy-on-write details for each file.
- Modes: *Recommended* (fileshred refuses where overwriting is not
  meaningful), *Acknowledge limits* (`--i-understand`: unlink only on SSD /
  CoW), *Unlink only*. `--force` and `--allow-hardlinked` are deliberately
  CLI-only.
- **Delete** opens a confirmation listing every file and its plan; you must
  type `delete`. It then runs the same command with
  `--json --yes --confirm-token <preview token> --progress-jsonl`. If any
  file or setting changed since the preview, fileshred deletes nothing and
  the widget shows the new preview.
- Progress comes from fileshred's JSON-lines events. **Cancel** sends SIGINT
  (same as Ctrl+C): the current file stops at the next chunk and is reported
  `overwrite_incomplete`, not unlinked.
- Results show each file's real outcome. Physical erasure is never claimed.

![preview](../../docs/screenshots/shred-preview.png)
![confirm](../../docs/screenshots/shred-confirm.png)

## privsec-meta

- Dropping files only **stages and inspects** them
  (`metaclean --json inspect -p POLICY -- FILES`): format, dimensions,
  metadata categories with what the policy removes / keeps / never removes
  (document content), embedded previews, and the field values (shown only in
  the panel).
- Policy picker from `metaclean --json policies`.
- **Clean** (default) writes `<name>.cleaned.<ext>` beside each original;
  metaclean never overwrites an existing output. **Replace (keep backup)**
  runs `--in-place` only after a confirmation; a backup is always kept
  (`--no-backup` and `--force` are never passed).
- Results show the output path, the re-scan and integrity/content
  verification, before → after per category, and the backup id. Unsupported
  or failed files say their metadata state is unknown.
- **Backups** lists backups with integrity checks (`--verify`); restore is
  previewed with `--dry-run`, then confirmed. A refused restore (for example,
  the file changed after cleaning) is shown, never forced.

![inspect](../../docs/screenshots/meta-inspect.png)
![backups](../../docs/screenshots/meta-backups.png)

## privsec-opsec

- Opening the panel only reads saved state (`opsec-check --json history
  list`, `history show latest`, `ack list`). An audit runs only when you
  press **Run audit**; *Keep in history* (`--save`) and *Skip sibling tools*
  (`--dry-run`) are visible switches. Cancel sends SIGINT.
- Counts of configuration issues / attention / info exclude acknowledged
  findings; **Unknown** counts findings whose evidence was not observed.
  Incomplete checks are called out as unknown, not passed. An empty review
  list says it is not proof of privacy.
- The comparison line shows new / gone / changed findings since the baseline
  (or the previous report), and warns when a check did not complete.
- **Acknowledge…** is offered only for observed, non-informational findings
  on the newest saved report: optional note, expiry (30 / 90 / 365 days or
  never). opsec-check refuses unavailable evidence. A new acknowledgement is
  shown as pending until the next audit applies it; inactive ones show why
  (expired, severity increased, evidence not observed).
- **History**: saved reports with counts; view any of them, set or clear the
  baseline.

![findings](../../docs/screenshots/opsec-findings.png)
![history](../../docs/screenshots/opsec-history.png)

## privsec-center

The Control Center: one tile per tool with what that tool's widget last
saw, gathered with `privsec --json list` and `privsec --json status` (IPC
to the running widgets only — no tool is run to build the overview).

- Tiles say **Not installed** (tool missing), **No widget** (CLI only) or
  **Not checked** (widget has not looked yet). The overall state is "ok" only
  when every installed widget positively reported ok; "To review" counts
  issues + attention and is shown neutral while tools are unchecked.
- **Check all** runs `privsec refresh`: the VPN, DNS, network, MAC, browser
  and OPSEC widgets re-read their read-only status (OPSEC reads saved history;
  it does not run an audit). Unreachable widgets are named. Status is collected
  again a few seconds later, and every 15 s while the panel is open.
- Clicking a tile runs `privsec open <tool>` and hands over to that tool's
  panel, which has its own confirmations for anything that changes the system.

![center](../../docs/screenshots/center-checked.png)
![center unchecked](../../docs/screenshots/center-initial.png)

## privsec-character

The Synthetic Character Studio for `fakeperson`. Every action is a
`fakeperson --json` command; the widget never reads API keys.

- **Create**: country and name set (from Fake Name Generator's own option
  list), gender, age range, count (1–100), seed, tag, biography. Profiles are
  saved to the library straight away and shown as previews with **Discard
  these** (previewing and then saving separately would spend free identities
  twice). Without a Fake Name Generator key the offline provider is used and
  the panel says so. Header pills show free identities left today and fal.ai
  spend against the limit.
- **Library**: search, favourites, JSON/CSV export to a new file in
  `~/Downloads`; detail view with portrait gallery, profile fields (reserved
  email and phone ranges named), biography, tags, attribution, and delete
  behind a confirmation.
- **Portrait**: fal.ai model browser, the chosen model's own size /
  aspect-ratio / image-count / seed options and published price, **Estimate
  cost** first, then a confirmation with the estimate and the budget left.
  Progress comes from `--progress`; Cancel sends SIGINT and the result says
  whether fal.ai charged. Nothing paid runs without both the estimate and
  the confirmation, and fakeperson itself refuses jobs over the limit.
- **Settings**: which keys are configured (never their values), the limit,
  file locations and data attribution.

![create](../../docs/screenshots/character-create.png)
![library](../../docs/screenshots/character-detail.png)
![portrait](../../docs/screenshots/character-portrait-confirm.png)

## Shell files

`tools/gen-widget-shell.py` generates the identical iNiR layer (Card,
Service, Panel, Widget, qmldir, widget.json) for each widget; State and View
are hand-written.

## Testing

```bash
tests/run-widget-test.sh privsec-vpn vpn-harness.qml [screenshot-dir]
tests/run-all-widgets.sh            # every widget harness
```

Runs the real `VpnState`/`VpnView` offscreen against fake `mullvadctl` and
`mullvad` binaries (`tests/fakes/`) and checks 10 behaviours (status,
relays, history, findings filtering, no exit check until asked, favorites,
explicit verification, location change argv, disconnect). Part of the
`qml-components` flake check.
