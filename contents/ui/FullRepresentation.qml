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
    property date lastUpdated: new Date(0)
    property string period: "day"

    signal refreshRequested()
    signal periodSelected(string period)

    readonly property var shares: Ccusage.modelShares(report)

    implicitWidth: Kirigami.Units.gridUnit * 22
    implicitHeight: layout.implicitHeight + Kirigami.Units.largeSpacing * 2

    function countText(value) {
        return Number(value || 0).toLocaleString(Qt.locale(), "f", 0);
    }

    function costText(value) {
        return "$" + Number(value || 0).toFixed(2);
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
                text: "Tokens " + Ccusage.periodLabel(page.period)
                font.bold: true
            }

            PlasmaComponents3.ToolButton {
                icon.name: "view-refresh"
                text: "Refresh"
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
                text: "Day"
                checkable: true
                checked: page.period === "day"
                onClicked: page.periodSelected("day")
            }
            PlasmaComponents3.Button {
                Layout.fillWidth: true
                text: "Week"
                checkable: true
                checked: page.period === "week"
                onClicked: page.periodSelected("week")
            }
            PlasmaComponents3.Button {
                Layout.fillWidth: true
                text: "Month"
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

        GridLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            columns: 2
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                text: "Input"
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: page.countText(page.report && page.report.inputTokens)
                horizontalAlignment: Text.AlignRight
            }

            PlasmaComponents3.Label {
                text: "Output"
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: page.countText(page.report && page.report.outputTokens)
                horizontalAlignment: Text.AlignRight
            }

            PlasmaComponents3.Label {
                text: "Cache read"
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: page.countText(page.report && page.report.cacheReadTokens)
                horizontalAlignment: Text.AlignRight
            }

            PlasmaComponents3.Label {
                text: "Cache write"
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: page.countText(page.report && page.report.cacheCreationTokens)
                horizontalAlignment: Text.AlignRight
            }

            PlasmaComponents3.Label {
                text: "Cost"
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: page.costText(page.report && page.report.totalCost)
                horizontalAlignment: Text.AlignRight
            }
        }

        PlasmaComponents3.Label {
            Layout.topMargin: Kirigami.Units.smallSpacing
            visible: page.shares.length > 0
            text: "By model"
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
                ? "Updated: " + Qt.formatTime(page.lastUpdated, "HH:mm:ss")
                : "Waiting for ccusage data..."
        }
    }
}
