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

    readonly property bool verticalPanel: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property real contentWidth: content.implicitWidth + Kirigami.Units.smallSpacing * 2
    readonly property real contentHeight: Math.max(content.implicitHeight, Kirigami.Units.iconSizes.small)

    implicitWidth: contentWidth
    implicitHeight: contentHeight

    hoverEnabled: true
    activeFocusOnTab: true

    Accessible.name: i18nd("plasma_applet_local.ccusage.daily", "ccusage tokens for today")
    Accessible.role: Accessible.Button

    onClicked: representation.activated()

    RowLayout {
        id: content
        anchors.centerIn: parent
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Label {
            text: (representation.verticalPanel ? "" : i18nd("plasma_applet_local.ccusage.daily", "Tokens:") + " ")
                + (representation.report && representation.report.ok
                    ? Ccusage.formatTokens(representation.report.totalTokens)
                    : "—")
            font.bold: true
            opacity: representation.stale ? 0.6 : 1
        }
    }
}
