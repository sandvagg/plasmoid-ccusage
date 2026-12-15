/*
    Pure widget logic: parsing the ccusage JSON report, formatting, and model
    shares. The module has no QML dependencies and is covered by tests in
    tests/.
*/

function emptyReport(date, error) {
    return {
        ok: error === null || error === undefined,
        error: error || null,
        date: date,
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

function modelTokens(model) {
    return (
        numberOf(model.inputTokens) +
        numberOf(model.outputTokens) +
        numberOf(model.cacheCreationTokens) +
        numberOf(model.cacheReadTokens)
    );
}

function parseReport(jsonText, todayIso) {
    if (typeof jsonText !== "string" || jsonText.trim() === "") {
        return emptyReport(todayIso, "ccusage returned no data");
    }

    var payload;
    try {
        payload = JSON.parse(jsonText);
    } catch (e) {
        return emptyReport(todayIso, "invalid JSON from ccusage");
    }

    var daily = payload && Array.isArray(payload.daily) ? payload.daily : [];
    var row = null;
    var fallback = null;
    for (var i = 0; i < daily.length; i++) {
        if (!daily[i] || daily[i].period !== todayIso) {
            continue;
        }
        if (!fallback) {
            fallback = daily[i];
        }
        if (daily[i].agent === "all") {
            row = daily[i];
            break;
        }
    }
    if (!row) {
        row = fallback;
    }

    if (!row) {
        return emptyReport(todayIso, null);
    }

    var report = emptyReport(todayIso, null);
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

function formatTokens(value) {
    var n = Math.round(numberOf(value));
    if (n < 1000) {
        return String(n);
    }

    var scaled = n / 1000;
    if (scaled < 999.95) {
        return trimZero(scaled.toFixed(1)) + "k";
    }

    scaled = n / 1000000;
    return trimZero(scaled.toFixed(1)) + "M";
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
        parseReport: parseReport,
        formatTokens: formatTokens,
        modelShares: modelShares,
    };
}
