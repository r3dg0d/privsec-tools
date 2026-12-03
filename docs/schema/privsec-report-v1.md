# `privsec.report/v1` — shared report envelope

Every tool in the ecosystem that produces an audit-style result emits this
envelope with `--json`. Consumers (opsec-check, `privsec`, the Quickshell
widgets) rely on it to tell **what was found** apart from **what could not be
checked**.

Machine-readable schema: [`privsec-report-v1.schema.json`](privsec-report-v1.schema.json)
(JSON Schema 2020-12). A minimal valid example is in
[`examples/report-v1.json`](examples/report-v1.json).

## Rules

1. **Unknown is never a pass.** If evidence could not be collected, the
   finding has `status: "unavailable"`; if it was collected but cannot be
   confirmed (for example a sibling tool with an unknown schema version),
   `status: "unverified"`. Consumers must not count either as passed.
2. **No numeric scores.** Severity is qualitative only.
3. **Additive evolution.** Producers may add fields. Consumers must ignore
   fields they do not know. Removing or changing the meaning of a field
   requires `privsec.report/v2`.
4. **Redaction by default.** Public IPs, MAC addresses, site names, file
   contents and secrets are not included unless the user asked for them.
5. **Stable IDs.** `findings[].id` is stable across runs for the same issue
   so baselines and acknowledgements can refer to it.

## Top level

| field | type | required | meaning |
|---|---|---|---|
| `schema` | `"privsec.report/v1"` | yes | envelope identifier |
| `tool` | string | yes | producing tool, e.g. `opsec-check` |
| `version` | string | yes | producing tool's version |
| `operation` | object | yes | see below |
| `state` | enum | yes | outcome of the whole operation |
| `checks` | array | no | how each sub-check ran |
| `findings` | array | yes | see below |
| `limitations` | string[] | yes | what this operation cannot establish |
| `errors` | array | no | `{ code, message }` for operation-level errors |

`state`:

| value | meaning |
|---|---|
| `succeeded` | everything that was enabled ran to completion |
| `partial` | some parts failed or timed out; the rest is reported |
| `failed` | the operation could not produce results |
| `unavailable` | a required dependency (tool, daemon, permission) is missing |
| `unverified` | results exist but could not be confirmed |
| `cancelled` | stopped by the user |

`operation`: `{ id, kind, started_at, finished_at, duration_ms?, deadline_secs? }`
with RFC 3339 timestamps. `id` is unique per run.

`checks[]`: `{ name, state, duration_ms, findings, error? }` where `state` is
`completed`, `failed`, `timed_out`, `skipped` or `cancelled`.

## Findings

| field | type | required | meaning |
|---|---|---|---|
| `id` | string | yes | stable identifier (`area.name`) |
| `title` | string | yes | one-line summary |
| `severity` | enum | yes | `informational`, `attention_recommended`, `configuration_issue` |
| `status` | enum | yes | `observed`, `unavailable`, `unverified` |
| `confidence` | enum | yes | `high` (read from an authoritative source), `medium` (inferred), `low` (weak heuristic) |
| `evidence` | array | no | `{ source, observation }` — where it came from and what was seen |
| `limitation` | string | no | what this finding cannot prove |
| `remediation_hints` | string[] | no | suggested next steps; never applied automatically |
| `check` | string | no | producing check |
| `related_tool` | string | no | tool that can investigate further |

## Versioning for consumers

- Accept `schema == "privsec.report/v1"`.
- For older producers without `schema`, a consumer may import a known legacy
  shape (pinned to specific producer versions) and should mark imported
  findings `unverified` when the producer version is outside the range it was
  written for.
- On any parse failure, produce an `unavailable` finding naming the tool;
  do not drop the failure silently.

## Adoption

| tool | status |
|---|---|
| opsec-check | emits v1 (`opsec-check --json audit`) |
| dnscheck, netidentity, macrandom, mullvadctl, browserprivacy, metaclean, fileshred | planned; currently tool-specific JSON that opsec-check imports with shape/version checks |
