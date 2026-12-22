# privsec-tools

Directory for a Linux-first **privacy / security / OPSEC** CLI toolkit.

Each tool is an **independent** open-source repository. This umbrella only
indexes them and optionally exposes a Nix package set. Install any tool on its
own — you do not need this repo.

> **Honesty:** these tools improve hygiene and situational awareness. They do
> **not** make you anonymous, untraceable, or perfectly secure.

## Tools

| Tool | Purpose | Language | GPU | Install | Version | Repo |
|------|---------|----------|-----|---------|---------|------|
| [macrandom](https://github.com/r3dg0d/macrandom) | MAC-address randomizer (NetworkManager-aware) | Rust | No | `cargo install --locked --git https://github.com/r3dg0d/macrandom --tag v0.2.0` or a [release binary](https://github.com/r3dg0d/macrandom/releases/tag/v0.2.0) | v0.2.0 | [link](https://github.com/r3dg0d/macrandom) |
| [mullvadctl](https://github.com/r3dg0d/mullvadctl) | Companion helpers for official Mullvad CLI | Rust | No | `cargo install --locked --git https://github.com/r3dg0d/mullvadctl --tag v0.2.0` or a [release binary](https://github.com/r3dg0d/mullvadctl/releases/tag/v0.2.0) | v0.2.0 | [link](https://github.com/r3dg0d/mullvadctl) |
| [fakeperson](https://github.com/r3dg0d/fakeperson) | Clearly-labelled synthetic characters and test data (Fake Name Generator, fal.ai portraits with a spending limit) | Python | No (portraits via fal.ai) | `nix run github:r3dg0d/fakeperson/v0.1.0` or `pip install git+https://github.com/r3dg0d/fakeperson@v0.1.0` | v0.1.0 | [link](https://github.com/r3dg0d/fakeperson) |
| [deepfake](https://github.com/r3dg0d/deepfake) | Research/VFX face-swap CLI (AlphaFace wrapper) | Python | Recommended | `pip install git+https://github.com/r3dg0d/deepfake` | v0.5.1rc6 (pre-release) | [link](https://github.com/r3dg0d/deepfake) |
| [aivoice](https://github.com/r3dg0d/aivoice) | Local text to speech and consented voice cloning (Fish Audio Drama 3), narration studio, experimental live voice | Python | Required (NVIDIA, 24 GB) | `nix run github:r3dg0d/aivoice/v0.1.0` | — | [v0.1.0](https://github.com/r3dg0d/aivoice/releases/tag/v0.1.0) |
| [metaclean](https://github.com/r3dg0d/metaclean) | Metadata inspect / scrub | Rust | No | `cargo install --locked --git https://github.com/r3dg0d/metaclean --tag v0.2.0` or a [release binary](https://github.com/r3dg0d/metaclean/releases/tag/v0.2.0) | v0.2.0 | [link](https://github.com/r3dg0d/metaclean) |
| [dnscheck](https://github.com/r3dg0d/dnscheck) | DNS privacy analyzer | Rust | No | `cargo install --locked --git https://github.com/r3dg0d/dnscheck --tag v0.2.0` or a [release binary](https://github.com/r3dg0d/dnscheck/releases/tag/v0.2.0) | v0.2.0 | [link](https://github.com/r3dg0d/dnscheck) |
| [netidentity](https://github.com/r3dg0d/netidentity) | Network identity snapshot / diff | Rust | No | `cargo install --locked --git https://github.com/r3dg0d/netidentity --tag v0.2.0` or a [release binary](https://github.com/r3dg0d/netidentity/releases/tag/v0.2.0) | v0.2.0 | [link](https://github.com/r3dg0d/netidentity) |
| [fileshred](https://github.com/r3dg0d/fileshred) | Honest secure-delete (SSD/CoW aware) | Rust | No | `cargo install --locked --git https://github.com/r3dg0d/fileshred --tag v0.2.0` or a [release binary](https://github.com/r3dg0d/fileshred/releases/tag/v0.2.0) | v0.2.0 | [link](https://github.com/r3dg0d/fileshred) |
| [browserprivacy](https://github.com/r3dg0d/browserprivacy) | Read-only browser privacy audit | Rust | No | `cargo install --locked --git https://github.com/r3dg0d/browserprivacy --tag v0.2.0` or a [release binary](https://github.com/r3dg0d/browserprivacy/releases/tag/v0.2.0) | v0.2.0 | [link](https://github.com/r3dg0d/browserprivacy) |
| [opsec-check](https://github.com/r3dg0d/opsec-check) | Umbrella host OPSEC audit | Rust | No | `cargo install --locked --git https://github.com/r3dg0d/opsec-check --tag v0.3.0` or a [release binary](https://github.com/r3dg0d/opsec-check/releases/tag/v0.3.0) | v0.3.0 | [link](https://github.com/r3dg0d/opsec-check) |

## NixOS

The eight Rust tools are available on `x86_64-linux` and `aarch64-linux`.
This umbrella commits `flake.lock` to pin its tool sources and Nix dependencies;
builds use those reviewed revisions until the lockfile is explicitly updated.
Each tool remains independently installable.

```bash
nix flake show github:r3dg0d/privsec-tools
nix build github:r3dg0d/privsec-tools#dnscheck
nix run github:r3dg0d/privsec-tools#dnscheck -- --help
nix run github:r3dg0d/privsec-tools#opsec-check -- --help
nix profile install github:r3dg0d/privsec-tools#macrandom
```

The default package contains documentation. Select a named tool to build or run
it. `opsec-check` is the existing host-audit CLI; this repository adds no separate
audit implementation. Python AI tools in the catalog are installed from their
own repositories, not from this Nix package set.

## The `privsec` command

One entry point for the toolkit. It is deliberately passive: it never runs an
audit, contacts the network, or calls anything that could ask for a password.

```bash
privsec list                  # tools, paths, versions, widgets
privsec doctor                # installation check; --json gives a privsec.report/v1
privsec status                # what each running widget last saw (iNiR IPC)
privsec refresh               # ask the read-only widgets to re-read their tools
privsec open [tool]           # open a tool's panel, or the Control Center
privsec dns status            # run a tool: short (vpn dns net mac browser shred meta opsec) or full name
privsec --json opsec audit    # a leading --json is passed on to the tool
```

Exit codes: 0 ok, 2 usage, 3 `doctor` found something to fix, 127 tool or
widget not installed; when running a tool, that tool's own exit code.

```bash
nix run github:r3dg0d/privsec-tools#privsec -- doctor
```

## Home Manager

```nix
# flake inputs
privsec-tools.url = "github:r3dg0d/privsec-tools";

# home-manager configuration
imports = [ inputs.privsec-tools.homeManagerModules.default ];
programs.privsec = {
  enable = true;
  # tools = [ "dns" "net" "opsec" ];   # default: all eight
  # widgets.enable = true;             # iNiR widgets + Control Center
  # desktopEntries = true;             # launcher entries (privsec open …)
};
```

Installs the selected tools and `privsec`, links each tool's iNiR widget and
the Control Center into `~/.config/inir/widgets/` with the tool's absolute
store path substituted, and adds launcher entries. It runs no tool, starts no
service and needs no root. `mullvadctl` still needs the Mullvad app/daemon,
and changing MAC addresses still goes through NetworkManager's own
authorisation, exactly as when the CLI is used directly. Reload widgets in iNiR
after switching.

## Benchmarks

Startup is about 1 ms for every Rust tool; see [docs/benchmarks.md](docs/benchmarks.md)
for operation timings and `bench/run.sh` to reproduce them (generated inputs only).

## Package checks

```bash
nix flake check --no-update-lock-file -L
```

This builds all eight Rust packages, runs their package tests and executes each
installed CLI with `--help`. CI runs these checks on native x86-64 and ARM64 Linux
runners. Help smoke checks do not audit or modify host state; they do not establish
that privileged operations, live network tools or browser audits work on every
machine.

Maintainers update individual tool inputs explicitly, for example:

```bash
nix flake update dnscheck
nix flake check --no-update-lock-file -L
```

Review the lockfile diff and resulting package tests before committing the
update. Tool changes are made in the individual repositories first.

## AI / model note

`fakeperson`, `deepfake`, and `aivoice` must **never** silently download large
weights: models are fetched only after an explicit confirmation, and you should
review upstream licenses first.

- **fakeperson**: clearly-labelled synthetic characters and test data;
  portraits through fal.ai only with a configured spending limit and per-job
  approval; no financial data, no identity documents, non-contactable contact
  details. Local image generation is not included yet.
- **deepfake** wraps [AlphaFace](https://arxiv.org/abs/2601.16429) (MIT code; Drive weights undocumented — not redistributed).
- **aivoice**: local text to speech with Fish Audio Drama 3; every saved voice
  records its consent basis, nothing is downloaded without confirmation, and
  impersonating real people is not allowed. *Built with Fish Audio.*

Synthetic-media tools are framed for research, VFX, avatars, filmmaking, and
**disclosed** synthetic media — not anonymity.

## Releases

Each tool is released from its own repository; Rust tools attach tested Linux
x86-64 and ARM64 binaries with SHA-256 sums. This flake pins every tool input
to its release tag; the catalog table lists the current versions.

## License

Umbrella docs: MIT. Individual tools carry their own licenses (MIT or Apache-2.0 for our code; upstream research code may differ — see each NOTICE).
