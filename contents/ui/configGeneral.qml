/*
    Configuration page: refresh interval, reporting period and currency.
*/
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami

KCMUtils.SimpleKCM {
    property alias cfg_refreshInterval: intervalSpin.value
    property int cfg_refreshIntervalDefault: 30
    property string cfg_period: "day"
    property string cfg_periodDefault: "day"
    property string cfg_currencySymbol: "$"
    property string cfg_currencySymbolDefault: "$"

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: periodBox
            Kirigami.FormData.label: i18nd("plasma_applet_local.ccusage.daily", "Period:")
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18nd("plasma_applet_local.ccusage.daily", "Day"), value: "day" },
                { text: i18nd("plasma_applet_local.ccusage.daily", "Week"), value: "week" },
                { text: i18nd("plasma_applet_local.ccusage.daily", "Month"), value: "month" }
            ]

            // The stored value may be missing in configs created before the
            // period setting existed; day is the fallback in that case.
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(cfg_period))
            onActivated: cfg_period = currentValue
        }

        QQC2.SpinBox {
            id: intervalSpin
            Kirigami.FormData.label: i18nd("plasma_applet_local.ccusage.daily", "Refresh interval (s):")
            from: 1
            to: 3600
        }

        ColumnLayout {
            spacing: Kirigami.Units.smallSpacing
            Kirigami.FormData.label: i18nd("plasma_applet_local.ccusage.daily", "Currency symbol:")

            QQC2.ComboBox {
                id: currencyBox
                Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                textRole: "text"
                valueRole: "value"
                model: [
                    { text: i18nd("plasma_applet_local.ccusage.daily", "US dollar ($)"), value: "$" },
                    { text: i18nd("plasma_applet_local.ccusage.daily", "Euro (€)"), value: "€" },
                    { text: i18nd("plasma_applet_local.ccusage.daily", "Russian ruble (₽)"), value: "₽" }
                ]

                // Fall back to the dollar if an older config stored a symbol that
                // is not one of the presets.
                Component.onCompleted: {
                    var index = indexOfValue(cfg_currencySymbol);
                    if (index < 0) {
                        cfg_currencySymbol = "$";
                        index = 0;
                    }
                    currentIndex = index;
                }
                onActivated: cfg_currencySymbol = currentValue
            }

            QQC2.Label {
                text: i18nd("plasma_applet_local.ccusage.daily", "Only the label changes; amounts are not converted.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
            }
        }
    }
}
