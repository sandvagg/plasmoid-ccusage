/*
    Compact representation for the panel: "Tokens: 4.2k".
*/
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

import "ccusage.js" as Ccusage

MouseArea {
    id: representation

    signal activated()

    property var report: null
    property bool stale: false
    property bool hasReport: false
    property string period: "day"

    readonly property string decimalSeparator: Number(1.5).toLocaleString(Qt.locale(), "f", 1).charAt(1)
    readonly property bool verticalPanel: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property real contentWidth: content.implicitWidth + Kirigami.Units.smallSpacing * 2
    readonly property real contentHeight: Math.max(content.implicitHeight, Kirigami.Units.iconSizes.small)
    readonly property string valueText: report && report.ok && hasReport
        ? Ccusage.formatTokens(report.totalTokens, decimalSeparator)
        : "—"
    readonly property string periodName: period === "week"
        ? i18nd("plasma_applet_local.ccusage.daily", "Tokens this week")
        : (period === "month"
            ? i18nd("plasma_applet_local.ccusage.daily", "Tokens this month")
            : i18nd("plasma_applet_local.ccusage.daily", "Tokens today"))

    implicitWidth: contentWidth
    implicitHeight: contentHeight

    hoverEnabled: true
    activeFocusOnTab: true

    Accessible.name: periodName + ": " + valueText
    Accessible.role: Accessible.Button

    onClicked: representation.activated()

    Keys.onReturnPressed: representation.activated()
    Keys.onSpacePressed: representation.activated()

    Rectangle {
        anchors.fill: parent
        radius: 3
        color: "transparent"
        border.width: representation.activeFocus ? 1 : 0
        border.color: Kirigami.Theme.focusColor
    }

    RowLayout {
        id: content
        anchors.centerIn: parent
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Label {
            text: (representation.verticalPanel ? "" : i18nd("plasma_applet_local.ccusage.daily", "Tokens:") + " ")
                + representation.valueText
            font.bold: true
            opacity: representation.stale ? 0.6 : 1
        }
    }
}
