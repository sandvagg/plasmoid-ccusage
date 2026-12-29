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

test("live ccusage version is supported", { skip }, () => {
    const raw = execFileSync("ccusage", ["--version"], { encoding: "utf8", timeout: 30_000 });
    const version = ccusage.parseVersion(raw);

    assert.ok(version, `could not parse a version from ${JSON.stringify(raw)}`);
    assert.equal(
        ccusage.versionAtLeast(version, ccusage.MINIMUM_VERSION),
        true,
        `ccusage ${version} is older than ${ccusage.MINIMUM_VERSION}`,
    );
});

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

test("live ccusage cache hit matches the report components", { skip }, () => {
    const raw = JSON.parse(runReport("day"));
    const rows = raw.daily;
    const report = ccusage.parseReport(JSON.stringify(raw), "day", localDate());
    if (!report.period) {
        return;
    }

    const row = rows.find((item) => item.period === report.period);
    assert.ok(row, `no row for ${report.period}`);
    const prompt = row.inputTokens + row.cacheReadTokens + row.cacheCreationTokens;
    const expected = prompt > 0
        ? Math.round((row.cacheReadTokens / prompt) * 1000) / 10
        : null;
    assert.equal(ccusage.cacheHit(report), expected);
});

function runSeries(period) {
    const command = ccusage.seriesCommandForPeriod(period);
    assert.ok(command, `${period} must have a series command`);
    const [program, ...args] = command.split(" ");
    return JSON.parse(
        execFileSync(program, args, {
            encoding: "utf8",
            maxBuffer: 16 * 1024 * 1024,
            timeout: 60_000,
        }),
    );
}

for (const period of ["day", "week", "month"]) {
    test(`live ccusage ${period} timeline covers the period`, { skip }, () => {
        const raw = runSeries(period);
        const series = ccusage.buildSeries(JSON.stringify(raw), period, localDate());

        assert.equal(series.ok, true);
        assert.equal(series.mode, period);
        assert.ok(series.points.length === 7 || series.points.length >= 28);

        const dates = series.points.map((point) => point.date);
        assert.equal(new Set(dates).size, dates.length);
        assert.ok(dates.includes(localDate()), `${period} must include today`);

        if (period === "week") {
            assert.equal(new Date(`${dates[0]}T00:00:00Z`).getUTCDay(), 1);
            assert.equal(dates.length, 7);
        } else if (period === "month") {
            const first = new Date(`${dates[0]}T00:00:00Z`);
            const last = new Date(`${dates[dates.length - 1]}T00:00:00Z`);
            assert.equal(last.getUTCMonth(), first.getUTCMonth());
            assert.equal(dates[0].slice(0, 7), localDate().slice(0, 7));
        } else {
            assert.equal(dates.length, 7);
            assert.equal(dates[6], localDate());
            const span = new Date(`${dates[6]}T00:00:00Z`) - new Date(`${dates[0]}T00:00:00Z`);
            assert.equal(span, 6 * 24 * 60 * 60 * 1000);
            assert.ok(series.points.every((point) => point.future === false));
        }

        const byDate = new Map(series.points.map((point) => [point.date, point]));
        const groups = new Map();
        for (const row of raw.daily) {
            if (!byDate.has(row.period)) {
                continue;
            }
            if (!groups.has(row.period)) {
                groups.set(row.period, []);
            }
            groups.get(row.period).push(row);
        }

        let expectedTokens = 0;
        let expectedCost = 0;
        for (const [date, rows] of groups) {
            const all = rows.find((row) => row.agent === "all");
            const tokens = all
                ? all.totalTokens
                : rows.reduce((sum, row) => sum + row.totalTokens, 0);
            const cost = all ? all.totalCost : rows.reduce((sum, row) => sum + row.totalCost, 0);
            const point = byDate.get(date);
            assert.equal(point.tokens, tokens, `tokens for ${date}`);
            assert.ok(Math.abs(point.cost - cost) < 1e-9, `cost for ${date}`);
            expectedTokens += tokens;
            expectedCost += cost;
        }

        assert.equal(series.totalTokens, expectedTokens);
        assert.ok(Math.abs(series.totalCost - expectedCost) < 1e-9);
        assert.equal(series.maxTokens, Math.max(...series.points.map((point) => point.tokens)));

        const todayPoint = series.points.find((point) => point.date === localDate());
        assert.equal(todayPoint.future, false);
        assert.ok(series.points.every((point) => point.future === (point.date > localDate())));
    });
}
