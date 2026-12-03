# PrivSec UI — shared Quickshell components

A small QML component library used by every PrivSec widget so they look and
behave like native parts of the iNiR desktop. The look is taken from the
`nixos-update-glass` updater widget: translucent plate, 22 px panel radius,
11–13 px card/control radii, 1 px primary hairlines, 110 ms colour
transitions, and the same indeterminate "sweep" activity bar.

![gallery](../docs/screenshots/ui-gallery.png)

## Using it in a widget

iNiR loads each widget from its own folder (through per-generation link
folders), so a widget cannot import files from a sibling folder by relative
path. The library is therefore **bundled into each widget** as a `ui/`
subfolder by the Nix packaging, and imported with:

```qml
import "ui"
```

Bind the theme to iNiR once, from the widget's root or service:

```qml
import qs.modules.common   // iNiR's Appearance
import "ui"

Component.onCompleted: Ps.bindAppearance(Appearance)
```

Every token then follows iNiR live (colours, fonts, blur). Without that call
(the gallery, tests) the library uses defaults matching iNiR's dark palette.

## Components

| Component | Purpose |
|---|---|
| `Ps` (singleton) | design tokens, `statusColor(keyword)`, `bindAppearance()` |
| `PsPlate`, `PsHeader` | panel surface and header (icon tile, title, actions, close) |
| `PsText`, `PsIcon` | text (plain-text by default — untrusted strings never render as markup) and Material Symbols |
| `PsButton`, `PsIconButton` | glass buttons: `normal` / `primary` / `danger`, `busy` state |
| `PsStatusChip` | status dot + label; running states pulse |
| `PsSectionHeader`, `PsCard`, `PsToolCard`, `PsExpandable` | layout and expandable detail rows |
| `PsSearchField`, `PsDropdown`, `PsToggle`, `PsSlider`, `PsSettingRow` | inputs |
| `PsProgressBar`, `PsActivity` | determinate / indeterminate progress |
| `PsMessage`, `PsEmptyState` | error, warning, unavailable, success, empty states with optional action |
| `PsConfirm` | explicit confirmation listing the exact effects; optional typed word |
| `PsDropArea` | file drop that only **adds** files to a list — it never starts an operation |
| `PsHistoryList` | time-ordered operation history |
| `PsMetric`, `PsLevelMeter`, `PsWaveform` | measured values; a missing measurement shows "—" with the reason, never 0 |
| `PsJob` | runs a backend command (argv, no shell) asynchronously with honest states |

### Status keywords

`Ps.statusColor()` maps the suite's shared keywords: `ok`/`succeeded`/
`connected`/`cleaned` → success; `attention`/`partial`/`unverified`/
`connecting` → warning; `issue`/`failed`/`error` → error; `running`/
`checking` → primary; everything else (`unknown`, `unavailable`, `skipped`,
`disconnected`) → muted. Unknown is never shown in the success colour.

### `PsJob`

```qml
PsJob {
    id: audit
    command: ["opsec-check", "--json", "audit"]
    onFinished: status => { if (status === "succeeded") model = result }
}
// audit.run(); audit.cancel()
```

`status` is one of `idle`, `running`, `succeeded`, `failed`, `cancelled`,
`timed_out`. With `expectJson` (default) a run only succeeds if stdout is a
JSON document; non-zero exits that still produce JSON keep the result
(tools use exit codes for findings). A program that cannot start (not
installed) is reported as `failed`, never left `running`.

## Rules for widgets built on this library

- Never block the UI thread; all backend work goes through `PsJob`.
- No placeholder buttons, fabricated metrics or fake connection indicators:
  show `unavailable` with a reason instead.
- Destructive or disruptive actions go through `PsConfirm`.
- Keyboard: every control is focusable with a visible focus ring; set
  `label`/`Accessible.name` on icon-only controls.

## Testing

```bash
cd quickshell
./run-qml-test.sh test-load.qml   # every component compiles and instantiates
./run-qml-test.sh test-job.qml    # PsJob outcome semantics (8 cases)
PS_GALLERY_SHOT=/tmp/gallery.png QT_QPA_PLATFORM=offscreen quickshell -p gallery.qml
```

Both tests run in `nix flake check` (`checks.<system>.qml-components`).
