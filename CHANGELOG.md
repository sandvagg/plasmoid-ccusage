# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.11.0] - 2026-12-29

### Changed

- UX review fixes: clearer cache hit share and cache timeline mode, localized
  dates and numbers, consistent loading/error/stale states, evenly spaced month
  axis ticks, pinned footer, clearer settings order and labels.
- Accessibility: exclusive button groups, keyboard support and dynamic
  accessible name in the panel, tooltips for bars and truncated model names.

## [0.10.0] - 2026-12-29

### Added

- Cache hit share in the popup (`Cache hit` row with cache read and prompt
  totals) and in the panel tooltip.
- `Cache` mode on the per-day timeline with a fixed 0–100% scale; days without
  prompt tokens show no bar and a `—` tooltip.
- The day series keeps the cache input, read and write components per day.

## [0.9.0] - 2026-12-18

### Added

- Interface translations for Russian, German, Spanish and French. Strings use
  `i18nd()` and the `.mo` catalogs follow the system locale; `install.sh`
  installs them into the user's XDG locale directory.

## [0.8.0] - 2026-12-18

### Changed

- The currency symbol setting is now a selector with US dollar (`$`), Euro
  (`€`) and Russian ruble (`₽`) presets instead of a free-text field.

## [0.7.1] - 2026-12-18

### Fixed

- The widget settings page is now registered with Plasma. Refresh interval,
  period and currency symbol were defined but never shown because the package
  lacked `contents/config/config.qml`.

## [0.7.0] - 2026-12-18

### Added

- A configurable currency symbol for cost display. The default remains `$`;
  set `₽`, `€` or another symbol in the widget settings. The widget labels the
  value reported by ccusage and does not convert currencies.

## [0.6.1] - 2026-12-18

### Fixed

- Timeline bars now have equal width regardless of their date labels, so days
  such as 15 are no longer wider than unlabeled days.

## [0.6.0] - 2026-12-18

### Added

- The Day tab now shows a compact rolling timeline of the last 7 days with the
  same tokens/cost toggle as Week and Month. Today is highlighted at the end of
  the series.

## [0.5.1] - 2026-12-18

### Fixed

- The popup no longer changes height when switching between Day, Week and
  Month. The timeline area is reserved for Day with a short explanation, so
  the header and the details stay in place.

## [0.5.0] - 2026-12-15

### Added

- Public project documentation: `SECURITY.md`, `CONTRIBUTING.md`, issue and
  pull request templates, and demo screenshots generated from mock data.
- Security CI: ShellCheck, zizmor for GitHub Actions and Gitleaks for secret
  scanning. GitHub Actions are pinned by commit SHA.
- Dependabot updates for GitHub Actions.

### Changed

- README rewritten for users: features, release installation, configuration,
  privacy and architecture.
- Development-only files are no longer part of the repository.

No widget behaviour changed in this release.

## [0.4.0] - 2026-12-15

### Changed

- The default refresh interval is 30 seconds instead of 5: usage changes slowly,
  and opening the popup, clicking the widget or pressing refresh still fetch
  immediately.

### Added

- A startup `ccusage --version` check. A missing or unrunnable command produces a
  readable error, and a version older than 20.0.0 produces a warning while the
  widget keeps working.
- A failed or empty refresh no longer blanks the widget: the last successful
  report is kept, the panel label is dimmed, and the popup shows the error and
  the time of the last good update.

## [0.3.0] - 2026-12-15

### Added

- Per-day timeline in the popup for the Week and Month periods, with a toggle
  between tokens and cost. Missing days are zero-filled, future days are dimmed
  and bar heights use the authoritative `totalTokens`/`totalCost` fields.
- The timeline is loaded lazily when the popup opens, so the panel refresh timer
  does not run the larger daily report on every tick.

## [0.2.0] - 2026-12-15

### Added

- Day, week and month reporting periods, switchable from the popup and the
  widget settings. Periods are calendar based: today, the current week starting
  on Monday, the current month.
- Parsing of the `weekly` and `monthly` ccusage reports, which share the row
  shape of `daily`.
- CI workflow running the logic tests and package checks (checksums, manifest
  fields, shell and Python syntax, English-only sources).

### Fixed

- The ccusage command and the parse period could disagree during a switch,
  showing an empty report until the next refresh.

## [0.1.0] - 2026-11-16

### Added

- Plasma 6 panel widget `local.ccusage.daily` showing today's token usage from
  the local ccusage CLI, with a popup for token components, cost and model
  shares.
- Offline ccusage invocation (`-O`), refresh interval setting and logic tests.

[0.11.0]: https://github.com/sandvagg/plasmoid-ccusage/compare/v0.10.0...v0.11.0
[0.10.0]: https://github.com/sandvagg/plasmoid-ccusage/compare/v0.9.0...v0.10.0
[0.9.0]: https://github.com/sandvagg/plasmoid-ccusage/compare/v0.8.0...v0.9.0
[0.8.0]: https://github.com/sandvagg/plasmoid-ccusage/compare/v0.7.1...v0.8.0
[0.7.1]: https://github.com/sandvagg/plasmoid-ccusage/compare/v0.7.0...v0.7.1
[0.7.0]: https://github.com/sandvagg/plasmoid-ccusage/compare/v0.6.1...v0.7.0
[0.6.1]: https://github.com/sandvagg/plasmoid-ccusage/compare/v0.6.0...v0.6.1
[0.6.0]: https://github.com/sandvagg/plasmoid-ccusage/compare/v0.5.1...v0.6.0
[0.5.1]: https://github.com/sandvagg/plasmoid-ccusage/compare/v0.5.0...v0.5.1
[0.5.0]: https://github.com/sandvagg/plasmoid-ccusage/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/sandvagg/plasmoid-ccusage/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/sandvagg/plasmoid-ccusage/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/sandvagg/plasmoid-ccusage/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/sandvagg/plasmoid-ccusage/releases/tag/v0.1.0
