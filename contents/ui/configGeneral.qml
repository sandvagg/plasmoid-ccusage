/*
    Configuration page: refresh interval, reporting period and currency symbol.
*/
import QtQuick
import QtQuick.Layouts
import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

KCMUtils.SimpleKCM {
    property alias cfg_refreshInterval: intervalSpin.value
    property string cfg_period: "day"
    property alias cfg_currencySymbol: currencyField.text

    Kirigami.FormLayout {
        PlasmaComponents3.SpinBox {
            id: intervalSpin
            Kirigami.FormData.label: "Refresh interval, s:"
            from: 1
            to: 3600
        }

        PlasmaComponents3.ComboBox {
            id: periodBox
            Kirigami.FormData.label: "Period:"
            textRole: "text"
            valueRole: "value"
            model: [
                { text: "Day", value: "day" },
                { text: "Week", value: "week" },
                { text: "Month", value: "month" }
            ]

            // The stored value may be missing in configs created before the
            // period setting existed; day is the fallback in that case.
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(cfg_period))
            onActivated: cfg_period = currentValue
        }

        PlasmaComponents3.TextField {
            id: currencyField
            Kirigami.FormData.label: "Currency symbol:"
            placeholderText: "$"

            // Keep a usable symbol when an older config has no value yet.
            Component.onCompleted: if (text.length === 0) {
                text = "$";
            }
        }
    }
}
