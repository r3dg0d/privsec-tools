# Tool matrix companion

The README table lists the tools, their purpose, install commands and reviewed
release versions. Follow each linked repository for current release details.

The Nix package set exposes these eight Rust tools on x86-64 and ARM64 Linux:
`macrandom`, `mullvadctl`, `dnscheck`, `netidentity`, `fileshred`, `metaclean`,
`browserprivacy`, and `opsec-check`. Exact source revisions are in `flake.lock`;
they can include maintenance commits newer than the published release tag.

`fakeperson` (Python) is also packaged here, pinned to its release tag, with the
Character Studio widget. `deepfake` is a catalog entry only.

`aivoice` (local Fish Audio Drama 3 text to speech) has its AI Voice Studio
widget here (`privsec-voice`: overview, models, voices, narration, live,
performance, settings). The widget is built by the flake; `aivoice` itself is
not packaged here yet. Its `privsec` command, Control Center tile and Home
Manager entry follow its first Drama 3 release, which this flake will pin.
