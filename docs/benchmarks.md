# Benchmarks

Measured 2026-12-09 with `bench/run.sh` (hyperfine 2.0, `-N`, 3 warm-up runs)
on an Intel Core i9-14900K (32 threads), NVMe SSD, ext4, NixOS 26.11. Release
binaries built from this flake: tools at their v0.2.0 / v0.3.0 sources,
`privsec` 0.1.0.

Reproduce:

```bash
nix shell nixpkgs#hyperfine nixpkgs#imagemagick nixpkgs#exiftool -c bench/run.sh
```

**Scope.** Only generated inputs are used. Nothing touches the network, the
VPN, NetworkManager or polkit. Tools that inspect live system state
(`dnscheck`, `netidentity`, `macrandom`, `mullvadctl`, an `opsec-check` audit)
are measured at startup only. Their real-world run time is dominated by the
system commands they query (`resolvectl`, `nmcli`, `ip`, `mullvad`), each
bounded by a timeout.

## Startup (`--version`)

| binary | mean | median |
|---|---:|---:|
| macrandom | 1.26 ms | 0.69 ms |
| mullvadctl | 1.28 ms | 0.81 ms |
| dnscheck | 0.76 ms | 0.58 ms |
| netidentity | 0.89 ms | 0.67 ms |
| fileshred | 0.63 ms | 0.52 ms |
| metaclean | 0.87 ms | 0.67 ms |
| browserprivacy | 0.77 ms | 0.60 ms |
| opsec-check | 1.06 ms | 0.58 ms |
| privsec (Python) | 24.30 ms | 23.02 ms |

## Operations

| operation | input | mean | median |
|---|---|---:|---:|
| `privsec --json list` | runs all 8 tools' `--version` | 37.5 ms | 34.2 ms |
| `metaclean --json inspect` | 12 MP JPEG (3.3 MB) with EXIF + GPS | 10.4 ms | 8.8 ms |
| `metaclean --json inspect -r` | 200 JPEGs (640×480, EXIF + GPS) | 17.4 ms | 16.8 ms |
| `metaclean --json scrub -o` | 12 MP JPEG → cleaned copy, verified | 170.2 ms | 168.4 ms |
| `fileshred delete --preview-json` | 100 files × 4 KiB (read-only plan) | 7.7 ms | 5.5 ms |
| `fileshred --json delete --force` | 256 MiB file, 3 passes (768 MiB written) + unlink | 0.57 s (3 runs: 0.56–0.59 s) | — |
| `browserprivacy --json report` | Firefox profile (3 000 prefs) + Helium profile | 4.0 ms | 3.6 ms |

## Notes

- `metaclean scrub` writes a cleaned copy and verifies it (an output is only
  reported `cleaned` when nothing removable is left). Where the 170 ms is
  spent has not been profiled.
- On SSDs `fileshred` refuses to overwrite unless acknowledged, because an
  overwrite cannot guarantee physical erasure there. The benchmark passes
  `--force` on its own generated file only to measure overwrite throughput.
- `privsec` is a Python script; its ~23 ms is interpreter start-up. It runs
  only on demand (CLI, Control Center refresh every 15 s while open).
- Spread between runs is a few milliseconds for sub-10 ms operations; compare
  medians.
