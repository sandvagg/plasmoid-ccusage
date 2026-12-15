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

test("formatTokens abbreviates large numbers to k and M", () => {
    assert.equal(ccusage.formatTokens(0), "0");
    assert.equal(ccusage.formatTokens(999), "999");
    assert.equal(ccusage.formatTokens(1000), "1k");
    assert.equal(ccusage.formatTokens(4200), "4.2k");
    assert.equal(ccusage.formatTokens(999999), "1M");
    assert.equal(ccusage.formatTokens(1000000), "1M");
    assert.equal(ccusage.formatTokens(1234567), "1.2M");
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
