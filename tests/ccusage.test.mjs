import test from "node:test";
import assert from "node:assert/strict";

import ccusage from "../contents/ui/ccusage.js";

const today = "2026-11-09";

function reportWith(daily, totals = {}) {
    return JSON.stringify({ daily, totals });
}

test("parseReport returns usage for today from the matching daily row", () => {
    const daily = [
        {
            period: "2026-11-08",
            agent: "all",
            inputTokens: 1,
            outputTokens: 1,
            cacheCreationTokens: 0,
            cacheReadTokens: 0,
            totalTokens: 2,
            totalCost: 0,
            modelBreakdowns: [],
        },
        {
            period: today,
            agent: "all",
            inputTokens: 100,
            outputTokens: 50,
            cacheCreationTokens: 10,
            cacheReadTokens: 1000,
            totalTokens: 1200,
            totalCost: 0.5,
            modelBreakdowns: [
                {
                    modelName: "model-a",
                    inputTokens: 80,
                    outputTokens: 40,
                    cacheCreationTokens: 10,
                    cacheReadTokens: 800,
                    cost: 0.4,
                },
                {
                    modelName: "model-b",
                    inputTokens: 20,
                    outputTokens: 10,
                    cacheCreationTokens: 0,
                    cacheReadTokens: 200,
                    cost: 0.1,
                },
            ],
        },
    ];

    const result = ccusage.parseReport(reportWith(daily), "day", today);

    assert.equal(result.ok, true);
    assert.equal(result.error, null);
    assert.equal(result.date, today);
    assert.equal(result.totalTokens, 1200);
    assert.equal(result.inputTokens, 100);
    assert.equal(result.outputTokens, 50);
    assert.equal(result.cacheCreationTokens, 10);
    assert.equal(result.cacheReadTokens, 1000);
    assert.equal(result.totalCost, 0.5);
    assert.deepEqual(
        result.models.map((m) => [m.name, m.tokens, m.cost]),
        [
            ["model-a", 930, 0.4],
            ["model-b", 230, 0.1],
        ],
    );
});

test("parseReport prefers the aggregated row over a per-source row", () => {
    const daily = [
        {
            period: today,
            agent: "tool-b",
            inputTokens: 500,
            outputTokens: 0,
            cacheCreationTokens: 0,
            cacheReadTokens: 0,
            totalTokens: 500,
            totalCost: 0.5,
            modelBreakdowns: [{ modelName: "model-a", inputTokens: 500, outputTokens: 0, cacheCreationTokens: 0, cacheReadTokens: 0, cost: 0.5 }],
        },
        {
            period: today,
            agent: "all",
            inputTokens: 1000,
            outputTokens: 0,
            cacheCreationTokens: 0,
            cacheReadTokens: 0,
            totalTokens: 1000,
            totalCost: 1,
            modelBreakdowns: [{ modelName: "model-a", inputTokens: 1000, outputTokens: 0, cacheCreationTokens: 0, cacheReadTokens: 0, cost: 1 }],
        },
    ];

    const result = ccusage.parseReport(reportWith(daily), "day", today);

    assert.equal(result.totalTokens, 1000);
    assert.equal(result.totalCost, 1);
    assert.equal(result.models.length, 1);
});

test("formatAmount uses the requested precision and decimal separator", () => {
    assert.equal(ccusage.formatAmount(12.3, 2), "12.30");
    assert.equal(ccusage.formatAmount(50.5, 2, ","), "50,50");
    assert.equal(ccusage.formatAmount(98.74, 1, ","), "98,7");
    assert.equal(ccusage.formatAmount(0, 2, ","), "0,00");
    assert.equal(ccusage.formatAmount(null, 2), "0.00");
});

test("cacheHit computes the prompt cache share and handles zero prompts", () => {
    assert.equal(ccusage.cacheHit({ inputTokens: 1_000_000, cacheReadTokens: 99_000_000, cacheCreationTokens: 0 }), 99);
    assert.equal(ccusage.cacheHit({ inputTokens: 0, cacheReadTokens: 50, cacheCreationTokens: 50 }), 50);
    assert.equal(ccusage.cacheHit({ inputTokens: 1, cacheReadTokens: 2, cacheCreationTokens: 0 }), 66.7);
    assert.equal(ccusage.cacheHit({ inputTokens: 0, cacheReadTokens: 0, cacheCreationTokens: 0 }), null);
    assert.equal(ccusage.cacheHit(null), null);
    assert.equal(ccusage.promptTokens({ inputTokens: 10, cacheReadTokens: 20, cacheCreationTokens: 30 }), 60);
    assert.equal(ccusage.promptTokens(null), 0);
});

test("formatTokens abbreviates large numbers to k and M", () => {
    assert.equal(ccusage.formatTokens(0), "0");
    assert.equal(ccusage.formatTokens(999), "999");
    assert.equal(ccusage.formatTokens(1000), "1k");
    assert.equal(ccusage.formatTokens(4200), "4.2k");
    assert.equal(ccusage.formatTokens(999999), "1M");
    assert.equal(ccusage.formatTokens(1000000), "1M");
    assert.equal(ccusage.formatTokens(1234567), "1.2M");
    assert.equal(ccusage.formatTokens(4200, ","), "4,2k");
    assert.equal(ccusage.formatTokens(1234567, ","), "1,2M");
    assert.equal(ccusage.formatTokens(1000, ","), "1k");
});

test("axisTickIndices spreads month labels and keeps the last day", () => {
    assert.deepEqual(ccusage.axisTickIndices(31, 5), [0, 8, 15, 23, 30]);
    assert.deepEqual(ccusage.axisTickIndices(30, 5), [0, 7, 15, 22, 29]);
    assert.deepEqual(ccusage.axisTickIndices(28, 5), [0, 7, 14, 20, 27]);
    assert.deepEqual(ccusage.axisTickIndices(7, 7), [0, 1, 2, 3, 4, 5, 6]);
    assert.deepEqual(ccusage.axisTickIndices(7, 5), [0, 2, 3, 5, 6]);
    assert.deepEqual(ccusage.axisTickIndices(0, 5), []);
});

test("modelShares computes token percentages per model and sorts them", () => {
    const report = {
        models: [
            { name: "model-a", tokens: 1, cost: 0 },
            { name: "model-b", tokens: 2, cost: 0 },
        ],
    };

    assert.deepEqual(ccusage.modelShares(report), [
        { name: "model-b", tokens: 2, percent: 66.7 },
        { name: "model-a", tokens: 1, percent: 33.3 },
    ]);

    assert.deepEqual(ccusage.modelShares({ models: [] }), []);
    assert.deepEqual(ccusage.modelShares({ models: [{ name: "model-a", tokens: 0, cost: 0 }] }), []);
});

test("parseReport reads the weekly section and keeps the latest row", () => {
    const weekly = [
        {
            period: "2026-12-07",
            agent: "all",
            inputTokens: 10,
            outputTokens: 5,
            cacheCreationTokens: 1,
            cacheReadTokens: 100,
            totalTokens: 116,
            totalCost: 0.2,
            modelBreakdowns: [{ modelName: "model-a", inputTokens: 10, outputTokens: 5, cacheCreationTokens: 1, cacheReadTokens: 100, cost: 0.2 }],
        },
        {
            period: "2026-12-14",
            agent: "all",
            inputTokens: 200,
            outputTokens: 100,
            cacheCreationTokens: 10,
            cacheReadTokens: 2000,
            totalTokens: 2310,
            totalCost: 1.5,
            modelBreakdowns: [
                { modelName: "model-a", inputTokens: 150, outputTokens: 70, cacheCreationTokens: 10, cacheReadTokens: 1500, cost: 1.1 },
                { modelName: "model-b", inputTokens: 50, outputTokens: 30, cacheCreationTokens: 0, cacheReadTokens: 500, cost: 0.4 },
            ],
        },
    ];

    const result = ccusage.parseReport(JSON.stringify({ weekly, totals: {} }), "week", today);

    assert.equal(result.ok, true);
    assert.equal(result.mode, "week");
    assert.equal(result.period, "2026-12-14");
    assert.equal(result.totalTokens, 2310);
    assert.equal(result.totalCost, 1.5);
    assert.deepEqual(
        result.models.map((m) => [m.name, m.tokens]),
        [
            ["model-a", 1730],
            ["model-b", 580],
        ],
    );
});

test("parseReport reads the monthly section", () => {
    const monthly = [
        {
            period: "2026-11",
            agent: "all",
            inputTokens: 1,
            outputTokens: 1,
            cacheCreationTokens: 0,
            cacheReadTokens: 0,
            totalTokens: 2,
            totalCost: 0.01,
            modelBreakdowns: [],
        },
        {
            period: "2026-12",
            agent: "all",
            inputTokens: 1000,
            outputTokens: 500,
            cacheCreationTokens: 0,
            cacheReadTokens: 0,
            totalTokens: 1500,
            totalCost: 3,
            modelBreakdowns: [{ modelName: "model-a", inputTokens: 1000, outputTokens: 500, cacheCreationTokens: 0, cacheReadTokens: 0, cost: 3 }],
        },
    ];

    const result = ccusage.parseReport(JSON.stringify({ monthly, totals: {} }), "month", today);

    assert.equal(result.mode, "month");
    assert.equal(result.period, "2026-12");
    assert.equal(result.totalTokens, 1500);
    assert.equal(result.models.length, 1);
});

test("parseReport returns an empty report when the requested section is absent", () => {
    const weeklyMissing = ccusage.parseReport(reportWith([{ period: today, agent: "all", totalTokens: 10 }]), "week", today);
    assert.equal(weeklyMissing.ok, true);
    assert.equal(weeklyMissing.mode, "week");
    assert.equal(weeklyMissing.totalTokens, 0);
    assert.deepEqual(weeklyMissing.models, []);

    const emptyBody = ccusage.parseReport("{}", "month", today);
    assert.equal(emptyBody.ok, true);
    assert.equal(emptyBody.totalTokens, 0);

    const brokenJson = ccusage.parseReport("{not json", "day", today);
    assert.equal(brokenJson.ok, false);
    assert.equal(brokenJson.error, "invalid JSON from ccusage");

    const blank = ccusage.parseReport("", "day", today);
    assert.equal(blank.ok, false);
    assert.equal(blank.error, "ccusage returned no data");
});

test("commandForPeriod maps each mode to its ccusage command", () => {
    assert.equal(ccusage.commandForPeriod("day"), "ccusage daily --json --last 1 -O");
    assert.equal(ccusage.commandForPeriod("week"), "ccusage weekly --json --last 1 -O");
    assert.equal(ccusage.commandForPeriod("month"), "ccusage monthly --json --last 1 -O");
    assert.equal(ccusage.commandForPeriod("quarter"), "ccusage daily --json --last 1 -O");
    assert.equal(ccusage.commandForPeriod(undefined), "ccusage daily --json --last 1 -O");
});

test("periodLabel and normalizePeriod fall back to the day mode", () => {
    assert.equal(ccusage.periodLabel("day"), "today");
    assert.equal(ccusage.periodLabel("week"), "this week");
    assert.equal(ccusage.periodLabel("month"), "this month");
    assert.equal(ccusage.periodLabel("year"), "today");
    assert.equal(ccusage.normalizePeriod("week"), "week");
    assert.equal(ccusage.normalizePeriod("month"), "month");
    assert.equal(ccusage.normalizePeriod(""), "day");
    assert.equal(ccusage.normalizePeriod(null), "day");
});

test("parseReport keeps totalTokens authoritative when components do not add up", () => {
    const daily = [
        {
            period: today,
            agent: "all",
            inputTokens: 10,
            outputTokens: 10,
            cacheCreationTokens: 0,
            cacheReadTokens: 0,
            totalTokens: 500,
            totalCost: 0.1,
            modelBreakdowns: [],
        },
    ];

    const result = ccusage.parseReport(reportWith(daily), "day", today);

    assert.equal(result.totalTokens, 500);
    assert.equal(result.inputTokens + result.outputTokens, 20);
});

function seriesRow(period, totalTokens, totalCost = 0, agent = "all", cache = {}) {
    return {
        period,
        agent,
        inputTokens: cache.inputTokens || 0,
        outputTokens: cache.outputTokens || 0,
        cacheCreationTokens: cache.cacheCreationTokens || 0,
        cacheReadTokens: cache.cacheReadTokens || 0,
        totalTokens,
        totalCost,
        modelBreakdowns: [],
    };
}

test("buildSeries fills the current week with zeroes for missing days", () => {
    const rows = [
        seriesRow("2026-11-01", 9999, 9.99),
        seriesRow("2026-11-09", 100, 1),
        seriesRow("2026-11-11", 50, 0.5),
    ];

    const series = ccusage.buildSeries(JSON.stringify({ daily: rows }), "week", "2026-11-09");

    assert.equal(series.ok, true);
    assert.equal(series.mode, "week");
    assert.deepEqual(
        series.points.map((point) => [point.date, point.tokens, point.cost]),
        [
            ["2026-11-09", 100, 1],
            ["2026-11-10", 0, 0],
            ["2026-11-11", 50, 0.5],
            ["2026-11-12", 0, 0],
            ["2026-11-13", 0, 0],
            ["2026-11-14", 0, 0],
            ["2026-11-15", 0, 0],
        ],
    );
    assert.deepEqual(
        series.points.map((point) => point.future),
        [false, true, true, true, true, true, true],
    );
    assert.equal(series.maxTokens, 100);
    assert.equal(series.maxCost, 1);
    assert.equal(series.totalTokens, 150);
    assert.equal(series.totalCost, 1.5);
});

test("buildSeries covers the whole current month and ignores other months", () => {
    const rows = [
        seriesRow("2026-10-31", 500, 5),
        seriesRow("2026-11-01", 10, 0.1),
        seriesRow("2026-11-09", 20, 0.2),
        seriesRow("2026-12-01", 700, 7),
    ];

    const series = ccusage.buildSeries(JSON.stringify({ daily: rows }), "month", "2026-11-09");

    assert.equal(series.points.length, 30);
    assert.equal(series.points[0].date, "2026-11-01");
    assert.equal(series.points[29].date, "2026-11-30");
    assert.equal(series.points[0].tokens, 10);
    assert.equal(series.points[8].tokens, 20);
    assert.equal(series.points[9].tokens, 0);
    assert.equal(series.points[9].future, true);
    assert.equal(series.points[29].future, true);
    assert.equal(series.maxTokens, 20);
    assert.equal(series.totalTokens, 30);
    assert.ok(Math.abs(series.totalCost - 0.3) < 1e-9);
});

test("buildSeries handles 31-day months and the year boundary", () => {
    const december = ccusage.buildSeries(
        JSON.stringify({ daily: [seriesRow("2026-12-31", 5, 0.5)] }),
        "month",
        "2026-12-31",
    );
    assert.equal(december.points.length, 31);
    assert.equal(december.points[0].date, "2026-12-01");
    assert.equal(december.points[30].date, "2026-12-31");
    assert.equal(december.points[30].future, false);
    assert.equal(december.points[30].tokens, 5);

    const january = ccusage.buildSeries(JSON.stringify({ daily: [] }), "month", "2027-01-01");
    assert.equal(january.points.length, 31);
    assert.equal(january.points[0].date, "2027-01-01");
    assert.equal(january.points[30].date, "2027-01-31");
    assert.equal(january.points[0].future, false);
    assert.equal(january.points[1].future, true);
});

test("buildSeries keeps cache components for each day", () => {
    const rows = [
        seriesRow("2026-11-09", 150, 1.5, "all", { inputTokens: 10, cacheReadTokens: 90, cacheCreationTokens: 50 }),
        seriesRow("2026-11-10", 100, 1, "tool-b", { inputTokens: 100, cacheReadTokens: 0 }),
        seriesRow("2026-11-10", 50, 0.5, "other", { inputTokens: 0, cacheReadTokens: 50 }),
    ];

    const series = ccusage.buildSeries(JSON.stringify({ daily: rows }), "week", "2026-11-09");

    assert.deepEqual(series.points[0], {
        date: "2026-11-09",
        tokens: 150,
        cost: 1.5,
        inputTokens: 10,
        cacheReadTokens: 90,
        cacheCreationTokens: 50,
        future: false,
    });
    assert.equal(series.points[1].inputTokens, 100);
    assert.equal(series.points[1].cacheReadTokens, 50);
    assert.equal(ccusage.cacheHit(series.points[0]), 60);
    assert.equal(ccusage.cacheHit(series.points[1]), 33.3);
    assert.equal(ccusage.cacheHit(series.points[2]), null);
});

test("buildSeries prefers the aggregated row and sums per-source rows otherwise", () => {
    const rows = [
        seriesRow("2026-11-09", 500, 5, "tool-b"),
        seriesRow("2026-11-09", 1000, 10, "all"),
        seriesRow("2026-11-10", 30, 0.3, "tool-b"),
        seriesRow("2026-11-10", 20, 0.2, "other"),
    ];

    const series = ccusage.buildSeries(JSON.stringify({ daily: rows }), "week", "2026-11-09");

    assert.equal(series.points[0].tokens, 1000);
    assert.equal(series.points[0].cost, 10);
    assert.equal(series.points[1].tokens, 50);
    assert.equal(series.points[1].cost, 0.5);
});

test("buildSeries covers the rolling last seven days for the day mode", () => {
    const rows = [
        seriesRow("2026-11-02", 999, 9.99),
        seriesRow("2026-11-03", 10, 1),
        seriesRow("2026-11-09", 50, 5),
    ];

    const series = ccusage.buildSeries(JSON.stringify({ daily: rows }), "day", "2026-11-09");

    assert.equal(series.ok, true);
    assert.equal(series.mode, "day");
    assert.deepEqual(
        series.points.map((point) => [point.date, point.tokens, point.cost]),
        [
            ["2026-11-03", 10, 1],
            ["2026-11-04", 0, 0],
            ["2026-11-05", 0, 0],
            ["2026-11-06", 0, 0],
            ["2026-11-07", 0, 0],
            ["2026-11-08", 0, 0],
            ["2026-11-09", 50, 5],
        ],
    );
    assert.ok(series.points.every((point) => point.future === false));
    assert.equal(series.maxTokens, 50);
    assert.equal(series.totalTokens, 60);
    assert.equal(series.totalCost, 6);
});

test("buildSeries reports bad input and tolerates a missing daily section", () => {
    const broken = ccusage.buildSeries("{not json", "week", today);
    assert.equal(broken.ok, false);
    assert.equal(broken.error, "invalid JSON from ccusage");
    assert.deepEqual(broken.points, []);

    const blank = ccusage.buildSeries("", "month", today);
    assert.equal(blank.ok, false);
    assert.equal(blank.error, "ccusage returned no data");

    const missing = ccusage.buildSeries("{}", "week", today);
    assert.equal(missing.ok, true);
    assert.equal(missing.points.length, 7);
    assert.equal(missing.totalTokens, 0);
    assert.equal(missing.maxTokens, 0);
});

test("seriesCommandForPeriod maps every period to a daily report", () => {
    assert.equal(ccusage.seriesCommandForPeriod("day"), "ccusage daily --json --last 7 -O");
    assert.equal(ccusage.seriesCommandForPeriod("week"), "ccusage daily --json --last 7 -O");
    assert.equal(ccusage.seriesCommandForPeriod("month"), "ccusage daily --json --last 31 -O");
    assert.equal(ccusage.seriesCommandForPeriod("quarter"), "ccusage daily --json --last 7 -O");
});

test("parseVersion extracts a semantic version from the CLI output", () => {
    assert.equal(ccusage.parseVersion("ccusage 20.0.51"), "20.0.51");
    assert.equal(ccusage.parseVersion("20.0.51"), "20.0.51");
    assert.equal(ccusage.parseVersion("ccusage v20.1.0-beta.1"), "20.1.0");
    assert.equal(ccusage.parseVersion("ccusage 20.0"), null);
    assert.equal(ccusage.parseVersion(""), null);
    assert.equal(ccusage.parseVersion(null), null);
});

test("versionAtLeast compares numeric segments", () => {
    assert.equal(ccusage.versionAtLeast("20.0.51", ccusage.MINIMUM_VERSION), true);
    assert.equal(ccusage.versionAtLeast("20.0.0", "20.0.0"), true);
    assert.equal(ccusage.versionAtLeast("20.0.1", "20.0.0"), true);
    assert.equal(ccusage.versionAtLeast("20.1.0", "20.0.9"), true);
    assert.equal(ccusage.versionAtLeast("19.9.9", "20.0.0"), false);
    assert.equal(ccusage.versionAtLeast("20.0.0", "20.0.1"), false);
    assert.equal(ccusage.versionAtLeast("", "20.0.0"), false);
    assert.equal(ccusage.versionAtLeast("20.0.0", "20.0"), true);
});

test("errorReport keeps the period and carries the message", () => {
    const report = ccusage.errorReport("ccusage not found", "month", today);

    assert.equal(report.ok, false);
    assert.equal(report.error, "ccusage not found");
    assert.equal(report.mode, "month");
    assert.equal(report.date, today);
    assert.equal(report.totalTokens, 0);
});
