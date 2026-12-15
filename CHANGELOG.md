# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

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

[0.2.0]: https://github.com/sandvagg/plasmoid-ccusage/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/sandvagg/plasmoid-ccusage/releases/tag/v0.1.0
