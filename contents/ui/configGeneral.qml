/*
    Configuration page: refresh interval.
*/
import QtQuick
import QtQuick.Layouts
import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

KCMUtils.SimpleKCM {
    property alias cfg_refreshInterval: intervalSpin.value

    Kirigami.FormLayout {
        PlasmaComponents3.SpinBox {
            id: intervalSpin
            Kirigami.FormData.label: "Refresh interval, s:"
            from: 1
            to: 3600
        }
    }
}
