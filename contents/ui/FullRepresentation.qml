/*
    Popup: details for the selected period, timeline and model shares.
*/
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

import "ccusage.js" as Ccusage

Item {
    id: page

    property var report: null
    property var series: null
    property date lastUpdated: new Date(0)
    property string period: "day"
    property string currencySymbol: "$"
    property bool stale: false
    property bool hasReport: false
    property bool busy: false
    property bool seriesBusy: false
    property string lastError: ""
    property string versionWarning: ""
    // Timeline measure, not persisted: the popup opens showing tokens.
    property string measure: "tokens"

    signal refreshRequested()
    signal periodSelected(string period)

    readonly property string decimalSeparator: Number(1.5).toLocaleString(Qt.locale(), "f", 1).charAt(1)
    readonly property var shares: Ccusage.modelShares(report)
    readonly property var tickIndices: Ccusage.axisTickIndices(
        series && Array.isArray(series.points) ? series.points.length : 0, 5)

    readonly property var bars: {
        var current = page.series;
        if (!current || !Array.isArray(current.points) || current.points.length === 0) {
            return [];
        }
        if (current.mode !== page.period) {
            return [];
        }
        var measure = page.measure;
        var max = Number(measure === "cost" ? current.maxCost : current.maxTokens) || 0;
        var today = Qt.formatDate(new Date(), "yyyy-MM-dd");
        return current.points.map(function (point, index) {
            var value;
            var factor = 0;
            var missing = false;
            if (measure === "cache") {
                value = Ccusage.cacheHit(point);
                if (value === null) {
                    missing = !point.future;
                } else {
                    factor = value / 100;
                }
            } else {
                value = Number(measure === "cost" ? point.cost : point.tokens) || 0;
                factor = max > 0 ? value / max : 0;
            }
            return {
                date: point.date,
                dateLabel: page.dateLabel(point.date),
                value: value,
                factor: factor,
                missing: missing,
                future: !!point.future,
                today: point.date === today,
                label: page.axisLabel(point, index),
            };
        });
    }

    implicitWidth: Kirigami.Units.gridUnit * 26
    // The popup keeps the same height for Day, Week and Month so switching tabs
    // does not move the header and the whole text block.
    readonly property int stableHeight: Kirigami.Units.gridUnit * 32
    implicitHeight: Math.max(stableHeight, layout.implicitHeight + Kirigami.Units.largeSpacing * 2)

    // The popup remembers its size in the applet config and stops following the
    // content afterwards. Pinning the layout hints to the content makes the
    // popup follow the stable height instead of a size saved by an older version.
    Layout.minimumWidth: implicitWidth
    Layout.maximumWidth: implicitWidth
    Layout.minimumHeight: implicitHeight
    Layout.maximumHeight: implicitHeight

    function countText(value) {
        return Number(value || 0).toLocaleString(Qt.locale(), "f", 0);
    }

    function tokenText(value) {
        return Ccusage.formatTokens(value, page.decimalSeparator);
    }

    function percentText(percent) {
        if (percent === null || percent === undefined) {
            return "—";
        }
        return i18nd("plasma_applet_local.ccusage.daily", "%1%",
            Ccusage.formatAmount(percent, 1, page.decimalSeparator));
    }

    function costText(value) {
        if (!page.hasReport) {
            return "—";
        }
        return i18nd("plasma_applet_local.ccusage.daily", "%1%2",
            page.currencySymbol,
            Ccusage.formatAmount(value, 2, page.decimalSeparator));
    }

    function cacheHitText(item) {
        var percent = Ccusage.cacheHit(item);
        if (percent === null) {
            return "—";
        }
        return i18nd("plasma_applet_local.ccusage.daily", "%1 (%2 of %3)",
            page.percentText(percent),
            page.tokenText(item.cacheReadTokens),
            page.tokenText(Ccusage.promptTokens(item)));
    }

    function barTooltip(bar) {
        if (page.measure === "cache") {
            if (bar.value === null) {
                return i18nd("plasma_applet_local.ccusage.daily", "no prompt tokens");
            }
            return page.percentText(bar.value);
        }
        if (page.measure === "cost") {
            return page.costText(bar.value);
        }
        return i18nd("plasma_applet_local.ccusage.daily", "%1 tokens", page.tokenText(bar.value));
    }

    function chartPlaceholder() {
        var current = page.series;
        if (current && current.mode !== page.period) {
            return i18nd("plasma_applet_local.ccusage.daily", "Loading…");
        }
        if (page.seriesBusy && page.bars.length === 0) {
            return i18nd("plasma_applet_local.ccusage.daily", "Loading…");
        }
        if (current && current.error) {
            return current.error;
        }
        if (!page.hasReport && page.report && page.report.error) {
            return page.report.error;
        }
        return i18nd("plasma_applet_local.ccusage.daily", "Waiting for ccusage data...");
    }

    function periodTitle() {
        if (page.period === "week") {
            return i18nd("plasma_applet_local.ccusage.daily", "Tokens this week");
        }
        if (page.period === "month") {
            return i18nd("plasma_applet_local.ccusage.daily", "Tokens this month");
        }
        return i18nd("plasma_applet_local.ccusage.daily", "Tokens today");
    }

    function capitalize(text) {
        var value = String(text || "");
        return value.length > 0 ? value.charAt(0).toUpperCase() + value.slice(1) : value;
    }

    function periodText() {
        var raw = page.report && page.report.period ? String(page.report.period) : "";
        if (!raw) {
            return page.report && page.report.date ? String(page.report.date) : "";
        }
        if (page.period === "month") {
            var parts = raw.split("-");
            if (parts.length >= 2) {
                var monthDate = new Date(Number(parts[0]), Number(parts[1]) - 1, 1);
                if (!isNaN(monthDate.getTime())) {
                    // Month names in the period line are standalone text and
                    // need the nominative form, not the date/genitive form.
                    return page.capitalize(Qt.locale().standaloneMonthName(
                        monthDate.getMonth(), Locale.LongFormat)) + " " + monthDate.getFullYear();
                }
            }
        }
        var start = new Date(raw + "T00:00:00");
        if (isNaN(start.getTime())) {
            return raw;
        }
        if (page.period === "week") {
            var end = new Date(start.getTime());
            end.setDate(end.getDate() + 6);
            return start.toLocaleDateString(Qt.locale(), "d MMM")
                + " – " + end.toLocaleDateString(Qt.locale(), "d MMM yyyy");
        }
        return start.toLocaleDateString(Qt.locale(), "d MMM yyyy");
    }

    function dateLabel(dateIso) {
        var date = new Date(dateIso + "T00:00:00");
        if (isNaN(date.getTime())) {
            return String(dateIso);
        }
        return date.toLocaleDateString(Qt.locale(), "d MMM");
    }

    function weekdayLabel(dateIso) {
        var labels = [
            i18nd("plasma_applet_local.ccusage.daily", "Sun"),
            i18nd("plasma_applet_local.ccusage.daily", "Mon"),
            i18nd("plasma_applet_local.ccusage.daily", "Tue"),
            i18nd("plasma_applet_local.ccusage.daily", "Wed"),
            i18nd("plasma_applet_local.ccusage.daily", "Thu"),
            i18nd("plasma_applet_local.ccusage.daily", "Fri"),
            i18nd("plasma_applet_local.ccusage.daily", "Sat")
        ];
        return labels[new Date(dateIso + "T00:00:00").getDay()];
    }

    function axisLabel(point, index) {
        if (page.period === "day" || page.period === "week") {
            return page.weekdayLabel(point.date);
        }
        if (page.tickIndices.indexOf(index) >= 0) {
            return String(Number(String(point.date).slice(8, 10)));
        }
        return "";
    }

    ColumnLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: page.periodTitle()
                font.bold: true
            }

            PlasmaComponents3.ToolButton {
                icon.name: "view-refresh"
                text: i18nd("plasma_applet_local.ccusage.daily", "Refresh")
                display: PlasmaComponents3.AbstractButton.IconOnly
                opacity: page.busy ? 0.5 : 1
                onClicked: page.refreshRequested()

                PlasmaComponents3.ToolTip {
                    text: page.busy
                        ? i18nd("plasma_applet_local.ccusage.daily", "Refreshing…")
                        : i18nd("plasma_applet_local.ccusage.daily", "Refresh")
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing

            QQC2.ButtonGroup {
                id: periodGroup
                buttons: [dayButton, weekButton, monthButton]
            }

            PlasmaComponents3.Button {
                id: dayButton
                Layout.fillWidth: true
                text: i18nd("plasma_applet_local.ccusage.daily", "Day")
                checkable: true
                checked: page.period === "day"
                onClicked: page.periodSelected("day")
            }
            PlasmaComponents3.Button {
                id: weekButton
                Layout.fillWidth: true
                text: i18nd("plasma_applet_local.ccusage.daily", "Week")
                checkable: true
                checked: page.period === "week"
                onClicked: page.periodSelected("week")
            }
            PlasmaComponents3.Button {
                id: monthButton
                Layout.fillWidth: true
                text: i18nd("plasma_applet_local.ccusage.daily", "Month")
                checkable: true
                checked: page.period === "month"
                onClicked: page.periodSelected("month")
            }
        }

        PlasmaComponents3.Label {
            text: page.periodText()
            opacity: 0.7
            font: Kirigami.Theme.smallFont
        }

        PlasmaComponents3.Label {
            text: page.hasReport && page.report && page.report.ok
                ? page.tokenText(page.report.totalTokens)
                : "—"
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 2
            font.bold: true
            opacity: page.stale ? 0.6 : 1
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            visible: !page.hasReport && page.report && page.report.error
            text: page.report && page.report.error ? page.report.error : ""
            color: Kirigami.Theme.negativeTextColor
            wrapMode: Text.Wrap
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            visible: page.versionWarning.length > 0
            text: page.versionWarning
            color: Kirigami.Theme.neutralTextColor
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            visible: page.stale && page.lastError.length > 0
            text: page.stale && page.lastError.length > 0
                ? "⚠ " + i18nd("plasma_applet_local.ccusage.daily", "Stale data: %1", page.lastError)
                : ""
            color: Kirigami.Theme.neutralTextColor
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
        }

        GridLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            columns: 2
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.smallSpacing
            opacity: page.stale ? 0.7 : 1

            PlasmaComponents3.Label {
                text: i18nd("plasma_applet_local.ccusage.daily", "Input")
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: page.hasReport ? page.countText(page.report && page.report.inputTokens) : "—"
                horizontalAlignment: Text.AlignRight
            }

            PlasmaComponents3.Label {
                text: i18nd("plasma_applet_local.ccusage.daily", "Output")
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: page.hasReport ? page.countText(page.report && page.report.outputTokens) : "—"
                horizontalAlignment: Text.AlignRight
            }

            PlasmaComponents3.Label {
                text: i18nd("plasma_applet_local.ccusage.daily", "Cache read")
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: page.hasReport ? page.countText(page.report && page.report.cacheReadTokens) : "—"
                horizontalAlignment: Text.AlignRight
            }

            PlasmaComponents3.Label {
                text: i18nd("plasma_applet_local.ccusage.daily", "Cache write")
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: page.hasReport ? page.countText(page.report && page.report.cacheCreationTokens) : "—"
                horizontalAlignment: Text.AlignRight
            }

            Item {
                implicitWidth: cacheHitLabel.implicitWidth
                implicitHeight: cacheHitLabel.implicitHeight

                PlasmaComponents3.Label {
                    id: cacheHitLabel
                    text: i18nd("plasma_applet_local.ccusage.daily", "Cache hit share")
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true

                    PlasmaComponents3.ToolTip {
                        visible: parent.containsMouse
                        text: i18nd("plasma_applet_local.ccusage.daily", "Share of prompt tokens served from cache: cache read / (input + cache read + cache write)")
                    }
                }
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: page.hasReport ? page.cacheHitText(page.report) : "—"
                horizontalAlignment: Text.AlignRight
            }

            PlasmaComponents3.Label {
                text: i18nd("plasma_applet_local.ccusage.daily", "Cost")
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: page.costText(page.report && page.report.totalCost)
                horizontalAlignment: Text.AlignRight
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                Layout.minimumHeight: Math.max(perDayLabel.implicitHeight, tokensButton.implicitHeight)

                QQC2.ButtonGroup {
                    id: measureGroup
                    buttons: [tokensButton, costButton, cacheButton]
                }

                PlasmaComponents3.Label {
                    id: perDayLabel
                    Layout.fillWidth: true
                    text: page.period === "day"
                        ? i18nd("plasma_applet_local.ccusage.daily", "Last 7 days")
                        : i18nd("plasma_applet_local.ccusage.daily", "Per day")
                    font.bold: true
                }
                PlasmaComponents3.Button {
                    id: tokensButton
                    text: i18nd("plasma_applet_local.ccusage.daily", "Tokens")
                    checkable: true
                    checked: page.measure === "tokens"
                    onClicked: page.measure = "tokens"
                }
                PlasmaComponents3.Button {
                    id: costButton
                    text: i18nd("plasma_applet_local.ccusage.daily", "Cost")
                    checkable: true
                    checked: page.measure === "cost"
                    onClicked: page.measure = "cost"
                }
                PlasmaComponents3.Button {
                    id: cacheButton
                    text: i18nd("plasma_applet_local.ccusage.daily", "Cache, %")
                    checkable: true
                    checked: page.measure === "cache"
                    onClicked: page.measure = "cache"
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 4

                Item {
                    anchors.fill: parent
                    anchors.topMargin: page.measure === "cache" ? 14 : 0
                    visible: page.bars.length > 0

                    Repeater {
                        model: page.bars

                        delegate: ColumnLayout {
                            id: barSlot
                            required property var modelData
                            required property int index
                            readonly property real step: parent.width / Math.max(1, page.bars.length)
                            x: index * step
                            y: 0
                            width: Math.max(1, step - 1)
                            height: parent.height
                            spacing: 2

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: parent.width
                                    height: barSlot.modelData.future || barSlot.modelData.missing
                                        ? 0
                                        : barSlot.modelData.factor <= 0
                                            ? (page.measure === "cache" ? 2 : 0)
                                            : Math.max(1, parent.height * barSlot.modelData.factor)
                                    radius: Math.min(2, width / 2)
                                    color: barSlot.modelData.future
                                        ? "transparent"
                                        : Kirigami.Theme.highlightColor
                                    opacity: barSlot.modelData.today || barMouse.containsMouse ? 1 : 0.7
                                }

                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: parent.width
                                    height: 1
                                    color: Kirigami.Theme.disabledTextColor
                                    opacity: 0.35
                                }

                                PlasmaComponents3.Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    visible: barSlot.modelData.missing
                                    text: "—"
                                    font: Kirigami.Theme.smallFont
                                    opacity: 0.7
                                }

                                MouseArea {
                                    id: barMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    Accessible.name: barSlot.modelData.dateLabel + " " + page.barTooltip(barSlot.modelData)

                                    PlasmaComponents3.ToolTip {
                                        visible: barMouse.containsMouse && !barSlot.modelData.future
                                        text: barSlot.modelData.dateLabel + " · " + page.barTooltip(barSlot.modelData)
                                    }
                                }
                            }

                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                text: barSlot.modelData.label
                                horizontalAlignment: Text.AlignHCenter
                                font: Kirigami.Theme.smallFont
                                opacity: barSlot.modelData.future ? 0.55 : 0.7
                                elide: Text.ElideRight
                            }
                        }
                    }
                }

                Rectangle {
                    visible: page.measure === "cache" && page.bars.length > 0
                    anchors.left: parent.left
                    anchors.right: parent.right
                    y: 13
                    height: 1
                    color: Kirigami.Theme.disabledTextColor
                    opacity: 0.5
                }

                PlasmaComponents3.Label {
                    visible: page.measure === "cache" && page.bars.length > 0
                    anchors.top: parent.top
                    anchors.right: parent.right
                    text: "100%"
                    font: Kirigami.Theme.smallFont
                    opacity: 0.65
                }

                PlasmaComponents3.Label {
                    anchors.centerIn: parent
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    visible: page.bars.length === 0
                    text: page.chartPlaceholder()
                    opacity: 0.6
                    font: Kirigami.Theme.smallFont
                }
            }
        }

        PlasmaComponents3.Label {
            Layout.topMargin: Kirigami.Units.largeSpacing
            visible: page.shares.length > 0
            text: i18nd("plasma_applet_local.ccusage.daily", "By model")
            font.bold: true
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            opacity: page.stale ? 0.7 : 1

            Repeater {
                model: page.shares

                delegate: ColumnLayout {
                    id: shareRow
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true

                        PlasmaComponents3.Label {
                            id: modelNameLabel
                            Layout.fillWidth: true
                            text: shareRow.modelData.name
                            elide: Text.ElideRight

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true

                                PlasmaComponents3.ToolTip {
                                    visible: parent.containsMouse && modelNameLabel.truncated
                                    text: shareRow.modelData.name
                                }
                            }
                        }
                        PlasmaComponents3.Label {
                            text: page.tokenText(shareRow.modelData.tokens)
                                + " · " + page.percentText(shareRow.modelData.percent)
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 6
                        radius: 3
                        color: Kirigami.Theme.alternateBackgroundColor

                        Rectangle {
                            width: parent.width * Math.min(100, shareRow.modelData.percent) / 100
                            height: parent.height
                            radius: 3
                            color: Kirigami.Theme.highlightColor
                        }
                    }
                }
            }
        }

        Item {
            Layout.fillHeight: true
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Kirigami.Theme.disabledTextColor
            opacity: 0.25
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            text: page.lastUpdated && page.lastUpdated.getTime() > 0
                ? (page.stale
                    ? i18nd("plasma_applet_local.ccusage.daily", "Last update: %1", Qt.formatTime(page.lastUpdated, "HH:mm"))
                    : i18nd("plasma_applet_local.ccusage.daily", "Updated: %1", Qt.formatTime(page.lastUpdated, "HH:mm")))
                : (!page.hasReport && page.report && page.report.error
                    ? i18nd("plasma_applet_local.ccusage.daily", "No data")
                    : i18nd("plasma_applet_local.ccusage.daily", "Waiting for ccusage data..."))
        }
    }
}
