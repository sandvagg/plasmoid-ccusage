/*
    Pure widget logic: parsing the ccusage JSON report, formatting, and model
    shares. The module has no QML dependencies and is covered by tests in
    tests/.
*/

var PERIODS = ["day", "week", "month"];

// The JSON contract and the commands used by the widget are tested against this
// version. Older releases may still work, but the widget warns about them.
var MINIMUM_VERSION = "20.0.0";

var SECTIONS = {
    day: "daily",
    week: "weekly",
    month: "monthly",
};

var COMMANDS = {
    day: "ccusage daily --json --last 1 -O",
    week: "ccusage weekly --json --last 1 -O",
    month: "ccusage monthly --json --last 1 -O",
};

var LABELS = {
    day: "today",
    week: "this week",
    month: "this month",
};

// The timeline is built from the daily report: Day shows a rolling last 7 days,
// Week the current calendar week and Month the current calendar month.
var SERIES_COMMANDS = {
    day: "ccusage daily --json --last 7 -O",
    week: "ccusage daily --json --last 7 -O",
    month: "ccusage daily --json --last 31 -O",
};

var DAY_MS = 24 * 60 * 60 * 1000;

function normalizePeriod(period) {
    return period === "week" || period === "month" ? period : "day";
}

function parseVersion(text) {
    var match = String(text || "").match(/(\d+)\.(\d+)\.(\d+)/);
    return match ? match[1] + "." + match[2] + "." + match[3] : null;
}

function versionAtLeast(version, minimum) {
    var left = String(version || "").split(".");
    var right = String(minimum || "").split(".");
    for (var i = 0; i < 3; i++) {
        var a = parseInt(left[i], 10);
        var b = parseInt(right[i], 10);
        if (!isFinite(a)) {
            return false;
        }
        if (!isFinite(b)) {
            b = 0;
        }
        if (a !== b) {
            return a > b;
        }
    }
    return true;
}

function commandForPeriod(period) {
    return COMMANDS[normalizePeriod(period)];
}

function periodLabel(period) {
    return LABELS[normalizePeriod(period)];
}

function seriesCommandForPeriod(period) {
    return SERIES_COMMANDS[normalizePeriod(period)];
}

function emptySeries(mode, error) {
    return {
        ok: error === null || error === undefined,
        error: error || null,
        mode: mode,
        points: [],
        maxTokens: 0,
        maxCost: 0,
        totalTokens: 0,
        totalCost: 0,
    };
}

// Calendar days are compared and iterated in UTC so that DST shifts cannot
// duplicate or skip a day.
function dayNumber(iso) {
    var parts = String(iso || "").split("-");
    if (parts.length !== 3) {
        return NaN;
    }
    var year = Number(parts[0]);
    var month = Number(parts[1]);
    var day = Number(parts[2]);
    if (!isFinite(year) || !isFinite(month) || !isFinite(day)) {
        return NaN;
    }
    var ms = Date.UTC(year, month - 1, day);
    return isFinite(ms) ? ms : NaN;
}

function isoDay(ms) {
    return new Date(ms).toISOString().slice(0, 10);
}

function seriesRange(period, todayIso) {
    var mode = normalizePeriod(period);
    var today = dayNumber(todayIso);
    if (!isFinite(today)) {
        return null;
    }
    if (mode === "day") {
        // Rolling window: today and the six days before it.
        return { from: today - 6 * DAY_MS, to: today };
    }
    if (mode === "week") {
        // Monday is the first day of the week.
        var weekday = new Date(today).getUTCDay();
        var offset = (weekday + 6) % 7;
        var monday = today - offset * DAY_MS;
        return { from: monday, to: monday + 6 * DAY_MS };
    }
    if (mode === "month") {
        var date = new Date(today);
        var year = date.getUTCFullYear();
        var month = date.getUTCMonth();
        return { from: Date.UTC(year, month, 1), to: Date.UTC(year, month + 1, 0) };
    }
    return { from: today, to: today };
}

function buildSeries(jsonText, period, todayIso) {
    var mode = normalizePeriod(period);
    if (typeof jsonText !== "string" || jsonText.trim() === "") {
        return emptySeries(mode, "ccusage returned no data");
    }

    var payload;
    try {
        payload = JSON.parse(jsonText);
    } catch (e) {
        return emptySeries(mode, "invalid JSON from ccusage");
    }

    var range = seriesRange(mode, todayIso);
    if (!range) {
        return emptySeries(mode, "invalid date");
    }

    var rows = rowsFor(payload, "day");
    var byDate = {};
    var i;
    for (i = 0; i < rows.length; i++) {
        var row = rows[i];
        if (!row || typeof row.period !== "string") {
            continue;
        }
        var at = dayNumber(row.period);
        if (!isFinite(at) || at < range.from || at > range.to) {
            continue;
        }
        if (!byDate[row.period]) {
            byDate[row.period] = {
                all: null,
                tokens: 0,
                cost: 0,
                inputTokens: 0,
                cacheReadTokens: 0,
                cacheCreationTokens: 0,
            };
        }
        if (row.agent === "all") {
            if (!byDate[row.period].all) {
                byDate[row.period].all = row;
            }
        } else {
            byDate[row.period].tokens += numberOf(row.totalTokens);
            byDate[row.period].cost += numberOf(row.totalCost);
            byDate[row.period].inputTokens += numberOf(row.inputTokens);
            byDate[row.period].cacheReadTokens += numberOf(row.cacheReadTokens);
            byDate[row.period].cacheCreationTokens += numberOf(row.cacheCreationTokens);
        }
    }

    var today = dayNumber(todayIso);
    var points = [];
    var maxTokens = 0;
    var maxCost = 0;
    var totalTokens = 0;
    var totalCost = 0;
    for (var ms = range.from; ms <= range.to; ms += DAY_MS) {
        var date = isoDay(ms);
        var entry = byDate[date];
        var tokens = 0;
        var cost = 0;
        var inputTokens = 0;
        var cacheReadTokens = 0;
        var cacheCreationTokens = 0;
        if (entry) {
            if (entry.all) {
                tokens = numberOf(entry.all.totalTokens);
                cost = numberOf(entry.all.totalCost);
                inputTokens = numberOf(entry.all.inputTokens);
                cacheReadTokens = numberOf(entry.all.cacheReadTokens);
                cacheCreationTokens = numberOf(entry.all.cacheCreationTokens);
            } else {
                tokens = entry.tokens;
                cost = entry.cost;
                inputTokens = entry.inputTokens;
                cacheReadTokens = entry.cacheReadTokens;
                cacheCreationTokens = entry.cacheCreationTokens;
            }
        }
        points.push({
            date: date,
            tokens: tokens,
            cost: cost,
            inputTokens: inputTokens,
            cacheReadTokens: cacheReadTokens,
            cacheCreationTokens: cacheCreationTokens,
            future: ms > today,
        });
        maxTokens = Math.max(maxTokens, tokens);
        maxCost = Math.max(maxCost, cost);
        totalTokens += tokens;
        totalCost += cost;
    }

    return {
        ok: true,
        error: null,
        mode: mode,
        points: points,
        maxTokens: maxTokens,
        maxCost: maxCost,
        totalTokens: totalTokens,
        totalCost: totalCost,
    };
}

function emptyReport(date, error) {
    return {
        ok: error === null || error === undefined,
        error: error || null,
        date: date,
        period: "",
        mode: "day",
        totalTokens: 0,
        inputTokens: 0,
        outputTokens: 0,
        cacheCreationTokens: 0,
        cacheReadTokens: 0,
        totalCost: 0,
        models: [],
    };
}

function numberOf(value) {
    return typeof value === "number" && isFinite(value) ? value : 0;
}

function promptTokens(item) {
    if (!item) {
        return 0;
    }
    return (
        numberOf(item.inputTokens) +
        numberOf(item.cacheReadTokens) +
        numberOf(item.cacheCreationTokens)
    );
}

function cacheHit(item) {
    var prompt = promptTokens(item);
    if (prompt <= 0) {
        return null;
    }
    return Math.round((numberOf(item.cacheReadTokens) / prompt) * 1000) / 10;
}

function errorReport(message, period, date) {
    var report = emptyReport(date, message || "ccusage failed");
    report.ok = false;
    report.mode = normalizePeriod(period);
    return report;
}

function modelTokens(model) {
    return (
        numberOf(model.inputTokens) +
        numberOf(model.outputTokens) +
        numberOf(model.cacheCreationTokens) +
        numberOf(model.cacheReadTokens)
    );
}

function rowsFor(payload, mode) {
    var section = SECTIONS[mode];
    return payload && Array.isArray(payload[section]) ? payload[section] : [];
}

function rowForPeriod(rows, mode, todayIso) {
    if (rows.length === 0) {
        return null;
    }
    if (mode !== "day") {
        // weekly and monthly reports carry one row per calendar period; the
        // latest one is the current week or month.
        return rows[rows.length - 1];
    }

    var row = null;
    var fallback = null;
    for (var i = 0; i < rows.length; i++) {
        if (!rows[i] || rows[i].period !== todayIso) {
            continue;
        }
        if (!fallback) {
            fallback = rows[i];
        }
        if (rows[i].agent === "all") {
            row = rows[i];
            break;
        }
    }
    return row || fallback;
}

function parseReport(jsonText, period, todayIso) {
    var mode = normalizePeriod(period);

    if (typeof jsonText !== "string" || jsonText.trim() === "") {
        return emptyReport(todayIso, "ccusage returned no data");
    }

    var payload;
    try {
        payload = JSON.parse(jsonText);
    } catch (e) {
        return emptyReport(todayIso, "invalid JSON from ccusage");
    }

    var row = rowForPeriod(rowsFor(payload, mode), mode, todayIso);
    if (!row) {
        var empty = emptyReport(todayIso, null);
        empty.mode = mode;
        return empty;
    }

    var report = emptyReport(todayIso, null);
    report.mode = mode;
    report.period = row.period ? String(row.period) : "";
    report.totalTokens = numberOf(row.totalTokens);
    report.inputTokens = numberOf(row.inputTokens);
    report.outputTokens = numberOf(row.outputTokens);
    report.cacheCreationTokens = numberOf(row.cacheCreationTokens);
    report.cacheReadTokens = numberOf(row.cacheReadTokens);
    report.totalCost = numberOf(row.totalCost);
    report.models = (Array.isArray(row.modelBreakdowns) ? row.modelBreakdowns : []).map(function (model) {
        return {
            name: String(model.modelName),
            tokens: modelTokens(model),
            cost: numberOf(model.cost),
        };
    });

    return report;
}

function formatAmount(value, decimals, separator) {
    var sep = separator === undefined || separator === null || separator === ""
        ? "."
        : String(separator);
    var digits = typeof decimals === "number" && isFinite(decimals) && decimals >= 0
        ? Math.floor(decimals)
        : 2;
    return numberOf(value).toFixed(digits).replace(".", sep);
}

function formatTokens(value, separator) {
    var sep = separator === undefined || separator === null || separator === ""
        ? "."
        : String(separator);
    var n = Math.round(numberOf(value));
    if (n < 1000) {
        return String(n);
    }

    var scaled = n / 1000;
    if (scaled < 999.95) {
        return trimZero(scaled.toFixed(1)).replace(".", sep) + "k";
    }

    scaled = n / 1000000;
    return trimZero(scaled.toFixed(1)).replace(".", sep) + "M";
}

// Pick evenly spaced axis ticks (indices into a date series) including the
// first and last item, so labels never collide on a 28-31 day month.
function axisTickIndices(count, maxTicks) {
    var n = Math.max(0, Math.floor(numberOf(count)));
    var max = Math.max(2, Math.floor(numberOf(maxTicks) || 5));
    if (n <= 0) {
        return [];
    }
    if (n <= max) {
        var all = [];
        for (var i = 0; i < n; i++) {
            all.push(i);
        }
        return all;
    }
    var ticks = [];
    for (var t = 0; t < max; t++) {
        var index = Math.round((t * (n - 1)) / (max - 1));
        if (ticks.length === 0 || ticks[ticks.length - 1] !== index) {
            ticks.push(index);
        }
    }
    return ticks;
}

function trimZero(text) {
    return text.replace(/\.0$/, "");
}

function modelShares(report) {
    var models = report && Array.isArray(report.models) ? report.models : [];
    var total = 0;
    var i;
    for (i = 0; i < models.length; i++) {
        total += numberOf(models[i].tokens);
    }
    if (total <= 0) {
        return [];
    }

    var shares = [];
    for (i = 0; i < models.length; i++) {
        shares.push({
            name: String(models[i].name),
            tokens: numberOf(models[i].tokens),
            percent: Math.round((numberOf(models[i].tokens) / total) * 1000) / 10,
        });
    }

    shares.sort(function (a, b) {
        if (b.tokens !== a.tokens) {
            return b.tokens - a.tokens;
        }
        return a.name < b.name ? -1 : a.name > b.name ? 1 : 0;
    });

    return shares;
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        PERIODS: PERIODS,
        parseReport: parseReport,
        formatTokens: formatTokens,
        formatAmount: formatAmount,
        promptTokens: promptTokens,
        cacheHit: cacheHit,
        modelShares: modelShares,
        commandForPeriod: commandForPeriod,
        periodLabel: periodLabel,
        normalizePeriod: normalizePeriod,
        parseVersion: parseVersion,
        versionAtLeast: versionAtLeast,
        errorReport: errorReport,
        seriesCommandForPeriod: seriesCommandForPeriod,
        buildSeries: buildSeries,
        axisTickIndices: axisTickIndices,
        MINIMUM_VERSION: MINIMUM_VERSION,
    };
}
