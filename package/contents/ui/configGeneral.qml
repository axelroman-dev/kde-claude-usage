import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_refreshMinutes: refresh.value
    property string cfg_panelLimit
    property alias cfg_showPanelText: showText.checked
    property alias cfg_useRemote: useRemote.checked
    property alias cfg_pythonPath: python.text

    Kirigami.FormLayout {
        QQC2.SpinBox {
            id: refresh
            Kirigami.FormData.label: i18n("Actualizar cada (min):")
            from: 1
            to: 120
        }

        QQC2.ComboBox {
            id: panelLimit
            Kirigami.FormData.label: i18n("Porcentaje en el panel:")
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Sesión (5 h)"), value: "session" },
                { text: i18n("Semanal"), value: "weekly" },
                { text: i18n("El más alto"), value: "max" }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(cfg_panelLimit))
            onActivated: cfg_panelLimit = currentValue
        }

        QQC2.CheckBox {
            id: showText
            text: i18n("Mostrar porcentaje junto al icono")
        }

        QQC2.CheckBox {
            id: useRemote
            text: i18n("Consultar límites de la suscripción (endpoint no oficial)")
        }

        QQC2.TextField {
            id: python
            Kirigami.FormData.label: i18n("Intérprete de Python:")
        }
    }
}
