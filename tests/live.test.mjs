/*
    Contract tests against the real ccusage CLI.

    They verify that the JSON shape the parser relies on still matches what the
    installed ccusage version emits. When ccusage is not available (CI without
    the CLI) every test in this file is skipped instead of failing.
*/
import test from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";

import ccusage from "../contents/ui/ccusage.js";

const SECTION_BY_PERIOD = { day: "daily", week: "weekly", month: "monthly" };

function ccusageAvailable() {
    try {
        execFileSync("ccusage", ["--version"], { stdio: "ignore" });
        return true;
    } catch {
        return false;
    }
}

function localDate(date = new Date()) {
    const pad = (value) => String(value).padStart(2, "0");
    return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`;
}

function runReport(period) {
    const [program, ...args] = ccusage.commandForPeriod(period).split(" ");
    return execFileSync(program, args, {
        encoding: "utf8",
        maxBuffer: 16 * 1024 * 1024,
        timeout: 60_000,
    });
}

const available = ccusageAvailable();
const skip = available ? false : "ccusage is not installed";

for (const period of ["day", "week", "month"]) {
    test(`live ccusage ${period} report parses`, { skip }, () => {
        const raw = JSON.parse(runReport(period));
        const rows = raw[SECTION_BY_PERIOD[period]];
        assert.ok(Array.isArray(rows), `${SECTION_BY_PERIOD[period]} must be an array`);

        const report = ccusage.parseReport(JSON.stringify(raw), period, localDate());
        assert.equal(report.ok, true);
        assert.equal(report.mode, period);

        if (rows.length === 0) {
            assert.equal(report.totalTokens, 0);
            return;
        }

        const row = rows[rows.length - 1];
        assert.equal(report.period, row.period);
        assert.equal(report.totalTokens, row.totalTokens);
        assert.equal(report.totalCost, row.totalCost);

        if (period === "day") {
            assert.equal(report.period, localDate());
        }

        const expectedModelTokens = row.modelBreakdowns.reduce(
            (sum, model) =>
                sum +
                model.inputTokens +
                model.outputTokens +
                model.cacheCreationTokens +
                model.cacheReadTokens,
            0,
        );
        const parsedModelTokens = report.models.reduce((sum, model) => sum + model.tokens, 0);
        assert.equal(parsedModelTokens, expectedModelTokens);
    });
}
