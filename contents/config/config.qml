/*
    Configuration model: registers the General settings page with Plasma.
*/
import QtQuick
import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: i18nd("plasma_applet_local.ccusage.daily", "General")
        icon: "preferences-system"
        source: "configGeneral.qml"
    }
}
