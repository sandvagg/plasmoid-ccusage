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

    readonly property int refreshInterval: Math.max(1, Number(Plasmoid.configuration.refreshInterval) || 5)
    readonly property string period: Ccusage.normalizePeriod(String(Plasmoid.configuration.period || "day"))

    property var report: Ccusage.parseReport('{"daily":[]}', root.period, Qt.formatDate(new Date(), "yyyy-MM-dd"))
    property date lastUpdated: new Date(0)
    property bool busy: false
    // Period of the request in flight, so a response is parsed with the same
    // mode it was requested for.
    property string requestedPeriod: "day"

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
            onActivated: {
                root.refresh();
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
        onRefreshRequested: function () {
            root.refresh();
            root.refreshSeries();
        }
        onPeriodSelected: function (selected) {
            // onPeriodChanged triggers the refresh once the new value reaches
            // the period binding; refreshing here would run the old command.
            Plasmoid.configuration.period = selected;
        }
    }

    toolTipMainText: "Tokens " + Ccusage.periodLabel(root.period)
    toolTipSubText: root.report.ok
        ? Ccusage.formatTokens(root.report.totalTokens) + " tokens"
        : (root.report.error || "No data")

    onPeriodChanged: function () {
        root.refresh();
        if (root.expanded) {
            root.refreshSeries();
        }
    }

    function refresh() {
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
        if (mode === "day") {
            // The daily report has no hourly breakdown, so there is nothing to
            // plot and no command to run.
            root.series = Ccusage.buildSeries("{}", mode, Qt.formatDate(new Date(), "yyyy-MM-dd"));
            return;
        }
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
            var parsed = Ccusage.parseReport(stdout, root.requestedPeriod, Qt.formatDate(new Date(), "yyyy-MM-dd"));

            if (!parsed.ok) {
                parsed.error = stderr.trim() || parsed.error || ("ccusage exited with code " + exitCode);
            }

            root.report = parsed;
            root.lastUpdated = new Date();

            // The period changed while the command was running: fetch again so
            // the popup never shows data for the previous period.
            if (root.requestedPeriod !== root.period) {
                root.refresh();
            }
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
                parsed.error = String(data["stderr"] || "").trim()
                    || parsed.error
                    || ("ccusage exited with code " + Number(data["exit code"]));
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
