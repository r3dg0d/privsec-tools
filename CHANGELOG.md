# Changelog

## Unreleased

- Add the engineering conventions (`docs/conventions.md`): CLI flags, exit codes, XDG storage and permissions, atomic writes, network consent, safety rules.
- Add the shared `privsec.report/v1` envelope: specification (`docs/schema/privsec-report-v1.md`), JSON Schema, example, and a flake check that validates them.

- Pin the existing Rust tool and Nix inputs in `flake.lock`.
- Check every tool package and installed help entrypoint; add native Linux x86-64/ARM64 CI.
- Expose named apps, including the existing opsec-check audit CLI.
- Document explicit input updates and correct stale catalog release versions.

## 0.1.0 — 2026-09-22

- Initial umbrella indexing all eleven PRIV/SEC CLI tools at v0.1.0.
