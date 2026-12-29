# ccusage widget for Plasma

Context: a Plasma panel widget that shows token usage for the selected calendar
period as reported by the local `ccusage` CLI.

## Language

**Report**:
The JSON document printed by `ccusage daily --json`; it contains a `daily`
array and a `totals` summary.
_Avoid_: response, output, dump

**Daily row**:
An element of the `daily` array for a single local date, aggregated across all
sources.
_Avoid_: entry, report line

**Usage for today**:
The daily row whose `period` matches the current local date. If there is no
such row, usage for today is zero.

**Period**:
The reporting window selected in the widget: `day` (today), `week` (the current
calendar week starting on Monday) or `month` (the current calendar month).
_Avoid_: range, interval (the refresh interval is a different setting)

**Period report**:
The ccusage report for the selected period: `daily`, `weekly` or `monthly`. All
three share one row shape, so a single parser handles them; only the section key
differs (`daily`, `weekly`, `monthly`).

**Series**:
The zero-filled list of calendar days in the selected period, one entry per day,
built from the `daily` report. Days without usage are present with zero tokens
and zero cost, and days after today are marked as future.
_Avoid_: history, range

**Timeline**:
The bar chart in the popup that draws the series, one bar per day. Shown for
Week and Month only: ccusage has no hourly breakdown, so Day has no timeline.

**Measure**:
What the timeline bars represent: `tokens` (from `totalTokens`) or `cost` (from
`totalCost`). The toggle lives in the popup and is not persisted.

**Model**:
An LLM name from `modelBreakdowns` of a daily row.
_Avoid_: engine, tool

**Tokens**:
The value of the `totalTokens` field of a daily row; the authoritative figure
for the panel text. The sum of the input/output/cache fields may differ from
`totalTokens`, so it is not used as the total.
_Avoid_: sum of components

**Model share**:
The ratio of the sum of token components of one model to the sum of the same
sums across all models for the period; used for the bars in the popup.

**Cache hit share**:
The share of prompt tokens served from cache:
`cacheReadTokens / (inputTokens + cacheReadTokens + cacheCreationTokens)`,
rounded to one decimal. Cache writes count as misses in the denominator. When
there are no prompt tokens the value is undefined and shown as `—`; no money
savings estimate is made. On the timeline it is plotted on a fixed 0–100%
scale, with a 100% reference line and a dash at the baseline for days without
prompt tokens.

**Cost**:
The value of the `totalCost` field. ccusage does not report a currency and the
widget does not convert it; the symbol shown before the value is selected in
the widget settings (US dollar `$`, Euro `€` or Russian ruble `₽`). For models
without a price the cost is understated, and ccusage reports their list in
`totals.unpricedModels`.

**Compact representation**:
The widget text in the panel, for example `Tokens: 4.2k`.

**Full representation**:
The popup with details for the selected period, the timeline for Week and Month,
and the model share bars.

**Refresh**:
Running `ccusage` and replacing the displayed data; happens on a timer and on
a click on the widget.

**Refresh interval**:
Seconds between automatic report runs (30 by default). Opening the popup,
clicking the widget and the refresh button run immediately.

**Stale report**:
The last successful report kept on screen after a failed refresh. The panel
label is dimmed, and the popup shows the error and the time of the last good
update.

**Version check**:
A single `ccusage --version` at startup. A missing or unrunnable command is an
error; a version below `MINIMUM_VERSION` (20.0.0) is a warning and is still
used.
