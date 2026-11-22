import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

MouseArea {
    id: compact

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property var lim: root.panelLimit
    readonly property real pct: lim ? Math.min(100, Math.max(0, lim.percent)) : 0
    readonly property bool showText: Plasmoid.configuration.showPanelText && lim !== null && !vertical

    Layout.minimumWidth: vertical ? -1 : row.implicitWidth
    Layout.preferredWidth: Layout.minimumWidth
    Layout.minimumHeight: vertical ? width : -1

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    onClicked: mouse => {
        if (mouse.button === Qt.MiddleButton) root.refresh(true)
        else root.expanded = !root.expanded
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        height: parent.height
        spacing: Kirigami.Units.smallSpacing

        // Anillo de progreso
        Item {
            Layout.preferredHeight: Math.min(compact.height, Kirigami.Units.iconSizes.medium) * 0.8
            Layout.preferredWidth: Layout.preferredHeight
            Layout.alignment: Qt.AlignVCenter

            Canvas {
                id: ring
                anchors.fill: parent
                property real value: compact.pct
                property color fg: compact.lim ? root.severityColor(compact.pct) : Kirigami.Theme.disabledTextColor
                property color bg: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.2)
                onValueChanged: requestPaint()
                onFgChanged: requestPaint()
                onWidthChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    const lw = Math.max(2, width * 0.16)
                    const r = (Math.min(width, height) - lw) / 2
                    const cx = width / 2, cy = height / 2
                    ctx.lineWidth = lw
                    ctx.lineCap = "round"
                    ctx.strokeStyle = bg
                    ctx.beginPath(); ctx.arc(cx, cy, r, 0, 2 * Math.PI); ctx.stroke()
                    if (value > 0) {
                        ctx.strokeStyle = fg
                        ctx.beginPath()
                        ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * value / 100)
                        ctx.stroke()
                    }
                }
            }

            PlasmaComponents3.Label {
                anchors.centerIn: parent
                visible: !compact.showText && compact.lim !== null && parent.width >= 22
                text: Math.round(compact.pct)
                font.pixelSize: parent.height * 0.36
                font.bold: true
            }
        }

        PlasmaComponents3.Label {
            visible: compact.showText
            text: Math.round(compact.pct) + "%"
            Layout.alignment: Qt.AlignVCenter
            font.bold: compact.pct >= 70
            color: compact.pct >= 70 ? root.severityColor(compact.pct) : Kirigami.Theme.textColor
        }
    }
}
