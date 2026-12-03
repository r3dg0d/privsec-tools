# PrivSec iNiR widgets

Each folder is an iNiR custom widget (same layout as `nixos-update-glass`):
`widget.json` manifest, a `*State.qml` singleton (backend state, standalone),
a `*View.qml` (panel content, standalone), and the iNiR-only shell: `*Card`
(sidebar/island pill), `*Service` (theme binding, IPC, lazy panel), `*Panel`
(layer-shell window) and `*Widget` (desktop widget).

| widget | backend | IPC target |
|---|---|---|
| `privsec-vpn` | `mullvadctl` ≥ 0.2, official `mullvad` CLI | `privsecVpn` (`open`, `close`, `toggle`, `refresh`, `status`) |

## Install (manual)

```bash
nix build .#privsec-vpn-widget
ln -s "$(readlink -f result)/share/inir/widgets/privsec-vpn" ~/.config/inir/widgets/privsec-vpn
```

then reload widgets in iNiR. A Home Manager module (planned) will do this
declaratively and pin backend binaries to store paths through the
`@mullvadctl@` placeholder in `VpnState.qml`.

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

## Testing

```bash
tests/run-widget-test.sh privsec-vpn vpn-harness.qml [screenshot-dir]
```

Runs the real `VpnState`/`VpnView` offscreen against fake `mullvadctl` and
`mullvad` binaries (`tests/fakes/`) and checks 10 behaviours (status,
relays, history, findings filtering, no exit check until asked, favorites,
explicit verification, location change argv, disconnect). Part of the
`qml-components` flake check.
