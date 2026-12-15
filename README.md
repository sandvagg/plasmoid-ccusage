# ccusage Daily Tokens — Plasma 6 widget

A panel widget that shows today's token usage reported by the local
[`ccusage`](https://ccusage.com) CLI. It works offline: the command runs with
`-O` and reads only local logs.

```
Tokens: 34.6M        ← compact panel representation
```

Clicking opens a popup with Input / Output / Cache read / Cache write / Cost
and bars showing the share of each model for today. For Week and Month the
popup also shows a per-day timeline, switchable between tokens and cost.

## Requirements

- KDE Plasma 6 (tested on 6.3.6);
- `ccusage` 20.0.0 or newer in `PATH` (tested with 20.0.51; on this machine
  `~/.local/bin/ccusage`);
- Node.js 24 — only to run the tests.

## Installation

```bash
./install.sh --test        # checks, tests and installation
```

Manually:

```bash
kpackagetool6 -t Plasma/Applet -i .
```

Updating after edits:

```bash
kpackagetool6 -t Plasma/Applet -u .
```

Adding to the panel: right-click the panel → "Add Widgets…" →
"ccusage Daily Tokens".

Removing:

```bash
kpackagetool6 -t Plasma/Applet -r local.ccusage.daily
```

## Configuration

Right-click the widget → "Configure Widget…" → refresh interval (30 seconds by
default) and reporting period. The period can also be switched from the popup:
Day, Week or Month. The widget also refreshes on click and when the popup opens.

Periods are calendar based: Day is today, Week is the current week starting on
Monday, Month is the current calendar month. Each mode maps to a single ccusage
command (`daily`, `weekly`, `monthly` with `--last 1`), so switching costs one
process launch.

For Week and Month the popup plots one bar per calendar day, including days
without usage (they are zero) and days still ahead (they are dimmed). The
timeline uses `ccusage daily --last 7` or `--last 31` and is fetched only when
the popup opens, so the panel timer stays cheap. Bar height always comes from
`totalTokens` (or `totalCost` in the cost mode), the same authoritative field as
the big number.

At startup the widget runs `ccusage --version`. A missing or unrunnable command
is reported in the popup and the tooltip; a version older than 20.0.0 produces a
warning but is still used. If a later refresh fails, the last successful report
stays on screen, the panel number is dimmed, and the popup says when the data
was last updated.

## Tests

```bash
node --test tests/*.test.mjs
```

Covered is the pure logic in `contents/ui/ccusage.js`: report parsing, picking
today's daily row, number formatting, model shares, building the zero-filled day
series for the timeline, and version parsing/comparison.
`tests/live.test.mjs` additionally checks the real ccusage output and version,
and is skipped when the CLI is absent. The QML layer is verified by hand in
Plasma.








## Layout

```
metadata.json                    KPlugin manifest for Plasma/Applet
CHANGELOG.md                     release notes
GLOSSARY.md                      project domain glossary
contents/config/main.xml         refresh interval (KConfigXT)
contents/ui/main.qml             PlasmoidItem: timer, click, ccusage launch
contents/ui/CompactRepresentation.qml   text for the panel
contents/ui/FullRepresentation.qml      popup with details and chart
contents/ui/configGeneral.qml    configuration page
contents/ui/ccusage.js           pure logic with no QML dependencies
tests/ccusage.test.mjs           logic tests on node:test
```

The command is launched through `Plasma5Support.DataSource` with
`engine: "executable"` — the standard QML way to start a process (it uses
QProcess internally). The timer and the click handler call
`connectSource("ccusage daily --json --last 1 -O")`; the popup timeline uses a
second data source with `ccusage daily --json --last 7` or `--last 31`.
