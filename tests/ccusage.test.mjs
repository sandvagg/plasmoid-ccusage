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

    const result = ccusage.parseReport(reportWith(daily), today);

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

    const result = ccusage.parseReport(reportWith(daily), today);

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
