/*
    Popup: details for today and model shares.
*/
import QtQuick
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
    property string lastError: ""
    property string versionWarning: ""
    // Timeline measure, not persisted: the popup opens showing tokens.
    property string measure: "tokens"

    signal refreshRequested()
    signal periodSelected(string period)

    readonly property var shares: Ccusage.modelShares(report)

    readonly property var bars: {
        var current = page.series;
        if (!current || !Array.isArray(current.points) || current.points.length === 0) {
            return [];
        }
        var measure = page.measure;
        var max = Number(measure === "cost" ? current.maxCost : current.maxTokens) || 0;
        var today = Qt.formatDate(new Date(), "yyyy-MM-dd");
        var last = current.points[current.points.length - 1].date;
        return current.points.map(function (point) {
            var value;
            var factor;
            if (measure === "cache") {
                value = Ccusage.cacheHit(point);
                factor = value === null ? 0 : value / 100;
            } else {
                value = Number(measure === "cost" ? point.cost : point.tokens) || 0;
                factor = max > 0 ? value / max : 0;
            }
            return {
                date: point.date,
                value: value,
                factor: factor,
                future: !!point.future,
                today: point.date === today,
                label: page.axisLabel(point, last),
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

    function costText(value) {
        return Ccusage.formatCost(value, page.currencySymbol);
    }

    function measureText(value) {
        if (page.measure === "cache") {
            return value === null || value === undefined ? "—" : Number(value).toFixed(1) + "%";
        }
        return page.measure === "cost" ? page.costText(value) : Ccusage.formatTokens(value);
    }

    function cacheHitText(item) {
        var percent = Ccusage.cacheHit(item);
        if (percent === null) {
            return "—";
        }
        return percent.toFixed(1) + "% · "
            + Ccusage.formatTokens(item.cacheReadTokens) + " / "
            + Ccusage.formatTokens(Ccusage.promptTokens(item));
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

    function axisLabel(point, last) {
        var day = Number(String(point.date).slice(8, 10));
        if (page.period === "day" || page.period === "week") {
            return page.weekdayLabel(point.date);
        }
        // A month has up to 31 bars, so only a few day numbers fit.
        if (day === 1 || day % 7 === 1 || point.date === last) {
            return String(day);
        }
        return "";
    }

    ColumnLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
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
                onClicked: page.refreshRequested()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Button {
                Layout.fillWidth: true
                text: i18nd("plasma_applet_local.ccusage.daily", "Day")
                checkable: true
                checked: page.period === "day"
                onClicked: page.periodSelected("day")
            }
            PlasmaComponents3.Button {
                Layout.fillWidth: true
                text: i18nd("plasma_applet_local.ccusage.daily", "Week")
                checkable: true
                checked: page.period === "week"
                onClicked: page.periodSelected("week")
            }
            PlasmaComponents3.Button {
                Layout.fillWidth: true
                text: i18nd("plasma_applet_local.ccusage.daily", "Month")
                checkable: true
                checked: page.period === "month"
                onClicked: page.periodSelected("month")
            }
        }

        PlasmaComponents3.Label {
            text: page.report && page.report.period
                ? page.report.period
                : (page.report && page.report.date ? page.report.date : "")
            opacity: 0.7
            font: Kirigami.Theme.smallFont
        }

        PlasmaComponents3.Label {
            text: page.report && page.report.ok ? Ccusage.formatTokens(page.report.totalTokens) : "—"
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 2
            font.bold: true
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            visible: page.report && !page.report.ok && page.report.error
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
            text: i18nd("plasma_applet_local.ccusage.daily", "Stale data: %1", page.lastError)
            color: Kirigami.Theme.negativeTextColor
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
        }

        GridLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            columns: 2
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                text: i18nd("plasma_applet_local.ccusage.daily", "Input")
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: page.countText(page.report && page.report.inputTokens)
                horizontalAlignment: Text.AlignRight
            }

            PlasmaComponents3.Label {
                text: i18nd("plasma_applet_local.ccusage.daily", "Output")
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: page.countText(page.report && page.report.outputTokens)
                horizontalAlignment: Text.AlignRight
            }

            PlasmaComponents3.Label {
                text: i18nd("plasma_applet_local.ccusage.daily", "Cache read")
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: page.countText(page.report && page.report.cacheReadTokens)
                horizontalAlignment: Text.AlignRight
            }

            PlasmaComponents3.Label {
                text: i18nd("plasma_applet_local.ccusage.daily", "Cache write")
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: page.countText(page.report && page.report.cacheCreationTokens)
                horizontalAlignment: Text.AlignRight
            }

            PlasmaComponents3.Label {
                text: i18nd("plasma_applet_local.ccusage.daily", "Cache hit")
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: page.cacheHitText(page.report)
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

                PlasmaComponents3.Label {
                    id: perDayLabel
                    Layout.fillWidth: true
                    text: page.period === "day" ? i18nd("plasma_applet_local.ccusage.daily", "Last 7 days") : i18nd("plasma_applet_local.ccusage.daily", "Per day")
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
                    text: i18nd("plasma_applet_local.ccusage.daily", "Cost")
                    checkable: true
                    checked: page.measure === "cost"
                    onClicked: page.measure = "cost"
                }
                PlasmaComponents3.Button {
                    text: i18nd("plasma_applet_local.ccusage.daily", "Cache")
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
                                    height: barSlot.modelData.factor <= 0
                                        ? 0
                                        : Math.max(1, parent.height * barSlot.modelData.factor)
                                    radius: Math.min(2, width / 2)
                                    color: barSlot.modelData.future
                                        ? "transparent"
                                        : Kirigami.Theme.highlightColor
                                    opacity: barSlot.modelData.today ? 1 : 0.7
                                }

                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: parent.width
                                    height: 1
                                    color: Kirigami.Theme.disabledTextColor
                                    opacity: 0.35
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true

                                    PlasmaComponents3.ToolTip {
                                        visible: parent.containsMouse
                                            && (page.measure === "cache" || barSlot.modelData.value > 0)
                                        text: barSlot.modelData.date
                                            + " · " + page.measureText(barSlot.modelData.value)
                                    }
                                }
                            }

                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                text: barSlot.modelData.label
                                horizontalAlignment: Text.AlignHCenter
                                font: Kirigami.Theme.smallFont
                                opacity: barSlot.modelData.future ? 0.4 : 0.7
                                elide: Text.ElideRight
                            }
                        }
                    }
                }

                PlasmaComponents3.Label {
                    anchors.centerIn: parent
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    visible: page.bars.length === 0
                    text: page.series && page.series.error
                        ? page.series.error
                        : i18nd("plasma_applet_local.ccusage.daily", "Waiting for ccusage data...")
                    opacity: 0.6
                    font: Kirigami.Theme.smallFont
                }
            }
        }

        PlasmaComponents3.Label {
            Layout.topMargin: Kirigami.Units.smallSpacing
            visible: page.shares.length > 0
            text: i18nd("plasma_applet_local.ccusage.daily", "By model")
            font.bold: true
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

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
                            Layout.fillWidth: true
                            text: shareRow.modelData.name
                            elide: Text.ElideRight
                        }
                        PlasmaComponents3.Label {
                            text: Ccusage.formatTokens(shareRow.modelData.tokens)
                                + " · " + shareRow.modelData.percent + "%"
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

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            text: page.lastUpdated && page.lastUpdated.getTime() > 0
                ? (page.stale
                    ? i18nd("plasma_applet_local.ccusage.daily", "Stale · last update %1", Qt.formatTime(page.lastUpdated, "HH:mm:ss"))
                    : i18nd("plasma_applet_local.ccusage.daily", "Updated: %1", Qt.formatTime(page.lastUpdated, "HH:mm:ss")))
                : (page.report && page.report.error
                    ? i18nd("plasma_applet_local.ccusage.daily", "No data")
                    : i18nd("plasma_applet_local.ccusage.daily", "Waiting for ccusage data..."))
        }
    }
}
