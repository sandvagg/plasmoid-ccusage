# ccusage Daily Tokens — Plasma 6 widget

[![CI](https://github.com/sandvagg/plasmoid-ccusage/actions/workflows/ci.yml/badge.svg)](https://github.com/sandvagg/plasmoid-ccusage/actions/workflows/ci.yml)
[![Security](https://github.com/sandvagg/plasmoid-ccusage/actions/workflows/security.yml/badge.svg)](https://github.com/sandvagg/plasmoid-ccusage/actions/workflows/security.yml)
[![Latest release](https://img.shields.io/github/v/release/sandvagg/plasmoid-ccusage)](https://github.com/sandvagg/plasmoid-ccusage/releases)
[![License](https://img.shields.io/github/license/sandvagg/plasmoid-ccusage)](LICENSE)

A small Plasma 6 panel widget that shows token usage reported by the local
[`ccusage`](https://ccusage.com) CLI. It is a thin, offline frontend: ccusage
does the parsing and pricing, the widget only displays the numbers.

| Day | Week | Month |
| --- | --- | --- |
| <img src="docs/screenshots/day.png" width="300" alt="Day view"> | <img src="docs/screenshots/week.png" width="300" alt="Week view with a per-day timeline"> | <img src="docs/screenshots/month.png" width="300" alt="Month view with a per-day timeline"> |

## Features

- Day, Week and Month reporting periods. Periods are calendar based: today, the
  current week starting on Monday, the current calendar month.
- The panel shows total tokens; the popup adds Input / Output / Cache read /
  Cache write / Cost and the share of each model.
- The popup shows the cache hit share — cache read out of all prompt tokens —
  with the cache read and prompt totals, and adds it to the panel tooltip.
- The popup plots a per-day timeline: the rolling last 7 days for Day, the
  calendar week for Week and the calendar month for Month. It is switchable
  between tokens, cost and cache hit percentage; missing days are zero-filled
  and future days are dimmed.
- Dates, numbers, percentages and costs follow the system locale; the currency
  symbol is selectable ($, €, ₽) and the UI is translated into ru, de, es, fr.
- Works offline: ccusage runs with `-O` and the widget makes no network requests.
- Configurable refresh interval (30 seconds by default). Opening the popup,
  clicking the widget and the refresh button fetch immediately.
- A missing or too-old ccusage is reported in the popup, and a failed refresh
  keeps the last good numbers marked as stale.

## Requirements

- KDE Plasma 6 (tested on 6.3.6); UI translations for Russian, German, Spanish
  and French follow the system locale;
- `ccusage` 20.0.0 or newer in `PATH` (tested with 20.0.51);
- Node.js 24 — only to run the tests.

The widget does not install ccusage. Install it with `npm install -g ccusage`
or follow the [ccusage documentation](https://ccusage.com), then check:

```bash
ccusage --version
```

## Installation

### From a release

Download `plasmoid-ccusage-0.11.0.tar.gz` from the
[releases page](https://github.com/sandvagg/plasmoid-ccusage/releases), then:

```bash
tar -xzf plasmoid-ccusage-0.11.0.tar.gz
cd plasmoid-ccusage-0.11.0

sha256sum -c checksums.sha256
./install.sh --test
```

### From source

```bash
git clone https://github.com/sandvagg/plasmoid-ccusage.git
cd plasmoid-ccusage
./install.sh --test --restart
```

`install.sh` picks installation or update on its own, checks the Plasma and
ccusage versions, and can restart `plasmashell` with `--restart`.

Manually:

```bash
kpackagetool6 -t Plasma/Applet -i .        # first install
kpackagetool6 -t Plasma/Applet -u .        # update
systemctl --user restart plasma-plasmashell.service
```

Adding to the panel: right-click the panel → "Add Widgets…" →
"ccusage Daily Tokens".

`install.sh` also copies the translation catalogs to
`${XDG_DATA_HOME:-~/.local/share}/locale`, where Plasma looks for them.
`kpackagetool6 -i .` alone installs the widget but not its translations.

Removing:

```bash
kpackagetool6 -t Plasma/Applet -r local.ccusage.daily
rm -f ~/.local/share/locale/*/LC_MESSAGES/plasma_applet_local.ccusage.daily.mo
```

## Configuration

Right-click the widget → "Configure Widget…" → refresh interval (30 seconds by
default), reporting period and currency symbol. The period can also be switched
from the popup: Day, Week or Month.

Costs are not converted: the widget only shows the configured currency symbol
before the value reported by ccusage. Choose US dollar (`$`), Euro (`€`) or
Russian ruble (`₽`) in the widget settings to match your provider.

Each period maps to one ccusage command (`daily`, `weekly` or `monthly` with
`--last 1`), so switching costs one process launch. The timeline uses
`ccusage daily --last 7` for Day and Week and `--last 31` for Month, and is
fetched only when the popup opens, so the panel timer stays cheap. Its cache
hit mode uses a fixed 0–100% scale; days without prompt tokens show a dash at
the baseline.

At startup the widget runs `ccusage --version`. A missing or unrunnable command
is reported in the popup and the tooltip; a version older than 20.0.0 produces a
warning but is still used. If a later refresh fails, the last successful report
stays on screen, the panel number is dimmed, and the popup says when the data
was last updated.

## Privacy

The widget is local-only:

- it runs the installed `ccusage` binary and reads its JSON output;
- it does not read the underlying tool logs, databases or configuration files itself;
- it does not make network requests, and `-O` keeps ccusage offline;
- it has no telemetry, analytics, accounts or crash reporting;
- the only network-capable component is ccusage itself, which the widget does
  not configure.

The startup version check is a local `ccusage --version` call.

## How it works

`main.qml` launches ccusage through `Plasma5Support.DataSource` with
`engine: "executable"` and parses the JSON in `contents/ui/ccusage.js`. The
widget deliberately does not duplicate ccusage's log parsing, deduplication or
pricing: ccusage stays the source of truth, and the widget stays small.

## Tests

```bash
node --test tests/*.test.mjs
```

Covered is the pure logic in `contents/ui/ccusage.js`: report parsing, row
selection, number formatting, model shares, the zero-filled day series for the
timeline, and version parsing/comparison. `tests/live.test.mjs` checks the real
ccusage output and version and is skipped when the CLI is absent. The QML layer
is verified by hand in Plasma.

CI also runs ShellCheck, zizmor (GitHub Actions audit), Gitleaks (secret scan)
and package checks (checksums, manifest fields, shell and Python syntax,
English-only sources).

## Layout

```
metadata.json                     KPlugin manifest for Plasma/Applet
CHANGELOG.md                      release notes
LICENSE                           MIT
contents/config/main.xml          refresh interval, period and currency (KConfigXT)
contents/ui/main.qml              timer, click, ccusage launch, version check
contents/ui/CompactRepresentation.qml   text in the panel
contents/ui/FullRepresentation.qml      popup, model bars and timeline
contents/ui/configGeneral.qml     configuration page
contents/ui/ccusage.js            pure parsing, series and formatting logic
tests/ccusage.test.mjs            logic tests on node:test
tests/live.test.mjs               live contract tests (skipped without ccusage)
translations/                     translation sources (JSON) and build script
locale/                           compiled .mo catalogs installed by install.sh
extras/ccusage-live               optional terminal live mode for ccusage
install.sh                        installation and update
checksums.sha256                  checksums of the package files
docs/screenshots/                 demo screenshots
.github/workflows/ci.yml          tests and package checks
.github/workflows/security.yml    ShellCheck, zizmor and Gitleaks
```

## License

MIT — see [LICENSE](LICENSE).
