/*
    Widget root: runs ccusage, keeps the last report and hands it to the compact
    and full representations.
*/
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support

import "ccusage.js" as Ccusage

PlasmoidItem {
    id: root

    readonly property int refreshInterval: Math.max(1, Number(Plasmoid.configuration.refreshInterval) || 30)
    readonly property string period: Ccusage.normalizePeriod(String(Plasmoid.configuration.period || "day"))
    readonly property string decimalSeparator: Number(1.5).toLocaleString(Qt.locale(), "f", 1).charAt(1)

    property var report: Ccusage.parseReport('{"daily":[]}', root.period, Qt.formatDate(new Date(), "yyyy-MM-dd"))
    property date lastUpdated: new Date(0)
    property bool busy: false
    // Period of the request in flight, so a response is parsed with the same
    // mode it was requested for.
    property string requestedPeriod: "day"

    // A failed response must not replace the last good report.
    property bool hasReport: false
    property bool stale: false
    property string lastError: ""

    // Version of the installed CLI, checked once at startup.
    property bool versionChecked: false
    property bool versionAvailable: false
    property bool versionBusy: false
    property string ccusageVersion: ""
    property string versionError: ""
    readonly property string versionWarning: root.ccusageVersion !== ""
        && !Ccusage.versionAtLeast(root.ccusageVersion, Ccusage.MINIMUM_VERSION)
        ? i18nd("plasma_applet_local.ccusage.daily", "ccusage %1 is older than %2; update it if the data looks wrong",
            root.ccusageVersion, Ccusage.MINIMUM_VERSION)
        : ""

    // Per-day timeline for the popup. It is fetched lazily when the popup
    // opens, not on every panel refresh.
    property var series: ({ ok: true, error: null, mode: "day", points: [], maxTokens: 0, maxCost: 0, totalTokens: 0, totalCost: 0 })
    property bool seriesBusy: false
    property bool seriesPending: false
    property string seriesRequestedPeriod: "day"
    property string seriesRequestedDate: ""

    preferredRepresentation: compactRepresentation

    Component {
        id: compactComponent

        CompactRepresentation {
            report: root.report
            stale: root.stale
            hasReport: root.hasReport
            period: root.period
            onActivated: {
                root.refresh(true);
                root.expanded = !root.expanded;
            }
        }
    }

    /*
        The panel reads the Layout hints from the compactRepresentation item,
        so the representation is wrapped in a Loader and the sizes are passed
        through explicitly, the way the digital clock widget does it.
    */
    compactRepresentation: Loader {
        sourceComponent: compactComponent

        Layout.fillWidth: false
        Layout.fillHeight: true
        Layout.minimumWidth: item ? item.implicitWidth : 0
        Layout.preferredWidth: item ? item.implicitWidth : 0
        Layout.maximumWidth: item ? item.implicitWidth : 0
        Layout.minimumHeight: item ? item.implicitHeight : 0
        Layout.preferredHeight: item ? item.implicitHeight : 0
        Layout.maximumHeight: item ? item.implicitHeight : 0
    }

    fullRepresentation: FullRepresentation {
        report: root.report
        series: root.series
        lastUpdated: root.lastUpdated
        period: root.period
        currencySymbol: String(Plasmoid.configuration.currencySymbol || "$")
        stale: root.stale
        hasReport: root.hasReport
        busy: root.busy
        seriesBusy: root.seriesBusy
        lastError: root.lastError
        versionWarning: root.versionWarning
        onRefreshRequested: function () {
            root.refresh(true);
            root.refreshSeries();
        }
        onPeriodSelected: function (selected) {
            // onPeriodChanged triggers the refresh once the new value reaches
            // the period binding; refreshing here would run the old command.
            Plasmoid.configuration.period = selected;
        }
    }

    toolTipMainText: {
        if (root.period === "week") {
            return i18nd("plasma_applet_local.ccusage.daily", "Tokens this week");
        }
        if (root.period === "month") {
            return i18nd("plasma_applet_local.ccusage.daily", "Tokens this month");
        }
        return i18nd("plasma_applet_local.ccusage.daily", "Tokens today");
    }
    toolTipSubText: {
        if (root.versionError) {
            return root.versionError;
        }
        var text = root.report.ok && root.hasReport
            ? i18nd("plasma_applet_local.ccusage.daily", "%1 tokens", Ccusage.formatTokens(root.report.totalTokens, root.decimalSeparator))
            : (root.report.error || i18nd("plasma_applet_local.ccusage.daily", "No data"));
        if (root.report.ok && root.hasReport) {
            var percent = Ccusage.cacheHit(root.report);
            if (percent !== null) {
                var percentText = i18nd("plasma_applet_local.ccusage.daily", "%1%", Ccusage.formatAmount(percent, 1, root.decimalSeparator));
                text += i18nd("plasma_applet_local.ccusage.daily", " · cache hit share %1", percentText);
            }
        }
        if (root.stale) {
            text += i18nd("plasma_applet_local.ccusage.daily", " (stale since %1)", Qt.formatTime(root.lastUpdated, "HH:mm"));
        }
        return text;
    }

    onPeriodChanged: function () {
        root.refresh();
        if (root.expanded) {
            root.refreshSeries();
        }
    }

    function localizedError(message) {
        if (!message) {
            return "";
        }
        if (message === "ccusage returned no data") {
            return i18nd("plasma_applet_local.ccusage.daily", "ccusage returned no data");
        }
        if (message === "invalid JSON from ccusage") {
            return i18nd("plasma_applet_local.ccusage.daily", "invalid JSON from ccusage");
        }
        if (message === "invalid date") {
            return i18nd("plasma_applet_local.ccusage.daily", "invalid date");
        }
        if (message === "ccusage failed") {
            return i18nd("plasma_applet_local.ccusage.daily", "ccusage failed");
        }
        return String(message);
    }

    function todayIso() {
        return Qt.formatDate(new Date(), "yyyy-MM-dd");
    }

    function fail(message) {
        root.lastError = message;
        if (root.hasReport) {
            // Keep the last good numbers and mark them stale instead of
            // blanking the widget on a transient error.
            root.stale = true;
            return;
        }
        root.report = Ccusage.errorReport(message, root.period, root.todayIso());
        root.stale = false;
    }

    function checkVersion() {
        if (root.versionBusy) {
            return;
        }
        root.versionBusy = true;
        versionExecutable.connectSource("ccusage --version");
    }

    function refresh(retryVersion) {
        if (!root.versionChecked || (retryVersion && !root.versionAvailable)) {
            root.checkVersion();
            return;
        }
        if (!root.versionAvailable) {
            return;
        }
        if (root.busy) {
            return;
        }
        // The command is derived from the same value that the response will be
        // parsed with, so a late period change cannot mix a weekly request with
        // a daily response.
        var mode = root.period;
        root.requestedPeriod = mode;
        root.busy = true;
        executable.connectSource(Ccusage.commandForPeriod(mode));
    }

    function refreshSeries() {
        var mode = root.period;
        if (root.seriesBusy) {
            root.seriesPending = true;
            return;
        }
        root.seriesRequestedPeriod = mode;
        root.seriesRequestedDate = Qt.formatDate(new Date(), "yyyy-MM-dd");
        root.seriesBusy = true;
        seriesExecutable.connectSource(Ccusage.seriesCommandForPeriod(mode));
    }

    onExpandedChanged: function () {
        if (root.expanded) {
            root.refresh();
            root.refreshSeries();
        }
    }

    Component.onCompleted: root.checkVersion()

    Timer {
        id: versionTimeout
        interval: 15000
        running: root.versionBusy
        repeat: false
        onTriggered: {
            if (!root.versionBusy) {
                return;
            }
            root.versionBusy = false;
            root.versionChecked = true;
            root.versionAvailable = false;
            root.versionError = i18nd("plasma_applet_local.ccusage.daily", "ccusage did not respond; check that it is installed and works in a terminal");
            root.fail(root.versionError);
        }
    }

    Timer {
        interval: root.refreshInterval * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    P5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []

        onNewData: function (sourceName, data) {
            executable.disconnectSource(sourceName);
            root.busy = false;

            var stdout = String(data["stdout"] || "");
            var stderr = String(data["stderr"] || "");
            var exitCode = Number(data["exit code"]);
            var parsed = Ccusage.parseReport(stdout, root.requestedPeriod, root.todayIso());

            var failure = "";
            if (exitCode !== 0) {
                failure = stderr.trim()
                    ? i18nd("plasma_applet_local.ccusage.daily", "Refresh failed: %1", stderr.trim())
                    : i18nd("plasma_applet_local.ccusage.daily", "ccusage exited with code %1", exitCode);
            } else if (!parsed.ok) {
                failure = stderr.trim()
                    ? i18nd("plasma_applet_local.ccusage.daily", "Refresh failed: %1", stderr.trim())
                    : (root.localizedError(parsed.error) || i18nd("plasma_applet_local.ccusage.daily", "ccusage returned no data"));
            }

            // The period changed while the command was running: drop this
            // response and fetch the selected period instead.
            if (root.requestedPeriod !== root.period) {
                root.refresh();
                return;
            }

            if (failure) {
                root.fail(failure);
                return;
            }

            root.report = parsed;
            root.hasReport = true;
            root.stale = false;
            root.lastError = "";
            root.lastUpdated = new Date();
        }
    }

    P5Support.DataSource {
        id: versionExecutable
        engine: "executable"
        connectedSources: []

        onNewData: function (sourceName, data) {
            versionExecutable.disconnectSource(sourceName);
            root.versionBusy = false;
            root.versionChecked = true;

            var stdout = String(data["stdout"] || "");
            var stderr = String(data["stderr"] || "").trim();
            var exitCode = Number(data["exit code"]);
            var version = exitCode === 0 ? Ccusage.parseVersion(stdout) : null;

            if (!version) {
                root.versionAvailable = false;
                root.ccusageVersion = "";
                root.versionError = stderr
                    ? i18nd("plasma_applet_local.ccusage.daily", "ccusage is not available (%1)", stderr)
                    : i18nd("plasma_applet_local.ccusage.daily", "ccusage is not available; install it and make sure it is in PATH");
                root.fail(root.versionError);
                return;
            }

            root.versionAvailable = true;
            root.ccusageVersion = version;
            root.versionError = "";
            root.refresh();
        }
    }

    P5Support.DataSource {
        id: seriesExecutable
        engine: "executable"
        connectedSources: []

        onNewData: function (sourceName, data) {
            seriesExecutable.disconnectSource(sourceName);
            root.seriesBusy = false;

            var parsed = Ccusage.buildSeries(
                String(data["stdout"] || ""),
                root.seriesRequestedPeriod,
                root.seriesRequestedDate
            );
            if (!parsed.ok) {
                var seriesStderr = String(data["stderr"] || "").trim();
                parsed.error = seriesStderr
                    ? i18nd("plasma_applet_local.ccusage.daily", "Refresh failed: %1", seriesStderr)
                    : (root.localizedError(parsed.error)
                        || i18nd("plasma_applet_local.ccusage.daily", "ccusage exited with code %1", Number(data["exit code"])));
            }

            // A stale period response is dropped; the pending refresh below
            // fetches the period that is selected now.
            if (root.seriesRequestedPeriod === root.period) {
                root.series = parsed;
            }
            if (root.seriesPending) {
                root.seriesPending = false;
                root.refreshSeries();
            }
        }
    }
}
