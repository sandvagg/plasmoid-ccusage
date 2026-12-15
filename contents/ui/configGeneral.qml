/*
    Configuration page: refresh interval and reporting period.
*/
import QtQuick
import QtQuick.Layouts
import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

KCMUtils.SimpleKCM {
    property alias cfg_refreshInterval: intervalSpin.value
    property string cfg_period: "day"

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
    }
}
