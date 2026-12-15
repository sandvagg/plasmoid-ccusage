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
        lastUpdated: root.lastUpdated
        period: root.period
        onRefreshRequested: root.refresh()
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

    onExpandedChanged: function () {
        if (root.expanded) {
            root.refresh();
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
}
