import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

MouseArea {
    id: compact

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    // Sin datos se dibuja un único anillo vacío
    readonly property var items: root.panelLimits.length > 0 ? root.panelLimits : [null]
    // Elementos elegidos en la configuración. En vertical solo caben el círculo o el porcentaje
    readonly property bool wantRing: Plasmoid.configuration.showRing
    readonly property bool wantPercent: Plasmoid.configuration.showPanelText
    readonly property bool percentInside: wantPercent && wantRing && ringSize >= 22
                                          && (vertical || Plasmoid.configuration.percentInRing)
    readonly property bool percentBeside: wantPercent && !percentInside && !(vertical && wantRing)
    readonly property bool showWindow: Plasmoid.configuration.showWindow && !vertical
    readonly property bool showReset: Plasmoid.configuration.showReset && !vertical
    readonly property real ringSize: Math.min(vertical ? width : height, Kirigami.Units.iconSizes.medium) * 0.8

    Layout.minimumWidth: vertical ? -1 : grid.implicitWidth
    Layout.preferredWidth: Layout.minimumWidth
    Layout.minimumHeight: vertical ? Math.max(width, grid.implicitHeight) : -1

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    onClicked: mouse => {
        if (mouse.button === Qt.MiddleButton) root.refresh(true)
        else root.expanded = !root.expanded
    }

    GridLayout {
        id: grid
        anchors.centerIn: parent
        flow: compact.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
        rows: compact.vertical ? -1 : 1
        columns: compact.vertical ? 1 : -1
        rowSpacing: Kirigami.Units.smallSpacing
        columnSpacing: Kirigami.Units.largeSpacing

        Repeater {
            model: compact.items

            delegate: RowLayout {
                id: entry

                required property var modelData
                readonly property bool hasData: !!modelData
                readonly property real pct: hasData ? Math.min(100, Math.max(0, modelData.percent)) : 0
                readonly property string resetText: {
                    root.tick
                    return hasData && compact.showReset ? root.fmtResetShort(modelData.resets_at) : ""
                }
                // Si no hay nada más que mostrar, se deja el círculo para que el widget no desaparezca
                readonly property bool showRing: compact.wantRing || !hasData
                    || !(compact.percentBeside || compact.showWindow || resetText.length > 0)

                spacing: Kirigami.Units.smallSpacing
                Layout.alignment: Qt.AlignCenter

                // Anillo de progreso
                Item {
                    visible: entry.showRing
                    Layout.preferredHeight: compact.ringSize
                    Layout.preferredWidth: compact.ringSize
                    Layout.alignment: Qt.AlignVCenter

                    Canvas {
                        anchors.fill: parent
                        property real value: entry.pct
                        property color fg: entry.hasData ? root.severityColor(entry.pct) : Kirigami.Theme.disabledTextColor
                        property color bg: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.2)
                        onValueChanged: requestPaint()
                        onFgChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.reset()
                            const lw = Math.max(2, width * 0.16)
                            const r = (Math.min(width, height) - lw) / 2
                            if (r <= 0) return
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
                        visible: compact.percentInside && entry.hasData
                        text: Math.round(entry.pct)
                        font.pixelSize: Math.max(1, parent.height * 0.36)
                        font.bold: true
                    }
                }

                // Ventana a la que corresponde el límite
                PlasmaComponents3.Label {
                    visible: compact.showWindow && entry.hasData
                    text: entry.hasData && entry.modelData.group === "session" ? i18n("5h") : i18n("7d")
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                    Layout.alignment: Qt.AlignVCenter
                }

                PlasmaComponents3.Label {
                    visible: compact.percentBeside && entry.hasData
                    text: Math.round(entry.pct) + "%"
                    Layout.alignment: Qt.AlignVCenter
                    font.bold: entry.pct >= 70
                    color: entry.pct >= 70 ? root.severityColor(entry.pct) : Kirigami.Theme.textColor
                }

                // Tiempo que falta para el reinicio
                PlasmaComponents3.Label {
                    visible: entry.resetText.length > 0
                    text: "↻ " + entry.resetText
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                    Layout.alignment: Qt.AlignVCenter
                }
            }
        }
    }
}
