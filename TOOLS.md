# Tool matrix companion

The README table lists the tools, their purpose, install commands and reviewed
release versions. Follow each linked repository for current release details.

The Nix package set exposes these eight Rust tools on x86-64 and ARM64 Linux:
`macrandom`, `mullvadctl`, `dnscheck`, `netidentity`, `fileshred`, `metaclean`,
`browserprivacy`, and `opsec-check`. Exact source revisions are in `flake.lock`;
they can include maintenance commits newer than the published release tag.

`fakeperson` and `aivoice` (Python) are also packaged here, pinned to their
release tags, with the Character Studio and AI Voice Studio widgets.
`deepfake` is a catalog entry only. `aivoice` needs an NVIDIA GPU with 24 GB
of VRAM; its runtime and models are downloaded separately, on request.
