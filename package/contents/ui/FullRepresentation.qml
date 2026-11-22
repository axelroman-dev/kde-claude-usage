import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PlasmaExtras.Representation {
    id: full

    readonly property var sub: root.stats ? root.stats.subscription : null
    readonly property var local: root.stats ? root.stats.local : null

    Layout.minimumWidth: Kirigami.Units.gridUnit * 20
    Layout.preferredWidth: Kirigami.Units.gridUnit * 24
    Layout.minimumHeight: Kirigami.Units.gridUnit * 18
    Layout.preferredHeight: Kirigami.Units.gridUnit * 32

    collapseMarginsHint: true

    // Margen interior entre los datos y los bordes de la ventana
    readonly property int pad: Kirigami.Units.largeSpacing * 2

    header: PlasmaExtras.PlasmoidHeading {
        RowLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Heading {
                level: 3
                text: i18n("Uso de Claude")
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            PlasmaComponents3.Label {
                visible: !!(full.sub && full.sub.plan)
                text: full.sub && full.sub.plan ? full.sub.plan.toUpperCase() : ""
                font.bold: true
                opacity: 0.7
            }
            PlasmaComponents3.ToolButton {
                icon.name: "internet-web-browser"
                onClicked: Qt.openUrlExternally("https://claude.ai/settings/usage")
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.text: i18n("Abrir claude.ai/settings/usage")
            }
            PlasmaComponents3.ToolButton {
                icon.name: "view-refresh"
                enabled: !root.loading
                onClicked: root.refresh(true)
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.text: i18n("Actualizar")
            }
        }
    }

    PlasmaComponents3.ScrollView {
        id: scroll
        anchors.fill: parent
        contentWidth: availableWidth
        contentHeight: content.implicitHeight + 2 * full.pad
        QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

        ColumnLayout {
            id: content
            x: full.pad
            y: full.pad
            width: scroll.availableWidth - 2 * full.pad
            spacing: Kirigami.Units.largeSpacing

            // ---------------- Estado / errores ----------------
            PlasmaComponents3.BusyIndicator {
                visible: root.stats === null && root.loading
                Layout.alignment: Qt.AlignHCenter
            }

            Kirigami.InlineMessage {
                Layout.fillWidth: true
                visible: text.length > 0
                type: full.sub && full.sub.stale ? Kirigami.MessageType.Warning : Kirigami.MessageType.Information
                text: root.lastError
                      || (full.sub && full.sub.error ? (full.sub.stale ? i18n("Datos en caché. %1", full.sub.error) : full.sub.error) : "")
            }

            // ---------------- Límites del plan ----------------
            Kirigami.Heading {
                level: 4
                text: i18n("Límites de la suscripción")
                visible: root.limits.length > 0
            }

            Repeater {
                model: root.limits
                delegate: ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    RowLayout {
                        Layout.fillWidth: true
                        PlasmaComponents3.Label {
                            text: modelData.label
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }
                        PlasmaComponents3.Label {
                            text: Math.round(modelData.percent) + "%"
                            font.bold: true
                            color: root.severityColor(modelData.percent)
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Kirigami.Units.smallSpacing * 2
                        radius: height / 2
                        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.15)
                        Rectangle {
                            width: parent.width * Math.min(100, Math.max(0, modelData.percent)) / 100
                            height: parent.height
                            radius: parent.radius
                            color: root.severityColor(modelData.percent)
                        }
                    }
                    PlasmaComponents3.Label {
                        text: { root.tick; return root.fmtReset(modelData.resets_at) }
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                    }
                }
            }

            // Reparto del uso semanal por producto
            PlasmaComponents3.Label {
                visible: !!(full.sub && full.sub.breakdown && full.sub.breakdown.length > 0)
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                font: Kirigami.Theme.smallFont
                text: {
                    if (!full.sub || !full.sub.breakdown) return ""
                    const parts = full.sub.breakdown.filter(r => r.percent > 0).map(r => r.name + " " + r.percent + "%")
                    return parts.length ? i18n("Uso semanal por producto: %1", parts.join(" · ")) : ""
                }
            }

            Kirigami.Separator { Layout.fillWidth: true; visible: root.limits.length > 0 }

            // ---------------- Estadísticas locales ----------------
            Kirigami.Heading {
                level: 4
                text: i18n("Tokens en este equipo")
                visible: full.local !== null
            }

            GridLayout {
                visible: full.local !== null
                Layout.fillWidth: true
                columns: 3
                columnSpacing: Kirigami.Units.largeSpacing
                rowSpacing: Kirigami.Units.smallSpacing

                PlasmaComponents3.Label { text: "" }
                PlasmaComponents3.Label { text: i18n("Hoy"); font.bold: true; Layout.alignment: Qt.AlignRight }
                PlasmaComponents3.Label { text: i18n("7 días"); font.bold: true; Layout.alignment: Qt.AlignRight }

                PlasmaComponents3.Label { text: i18n("Entrada") }
                PlasmaComponents3.Label { text: full.local ? root.fmtTokens(full.local.today.input) : ""; Layout.alignment: Qt.AlignRight }
                PlasmaComponents3.Label { text: full.local ? root.fmtTokens(full.local.week.input) : ""; Layout.alignment: Qt.AlignRight }
                PlasmaComponents3.Label { text: i18n("Salida") }
                PlasmaComponents3.Label { text: full.local ? root.fmtTokens(full.local.today.output) : ""; Layout.alignment: Qt.AlignRight }
                PlasmaComponents3.Label { text: full.local ? root.fmtTokens(full.local.week.output) : ""; Layout.alignment: Qt.AlignRight }
                PlasmaComponents3.Label { text: i18n("Caché (lectura)") }
                PlasmaComponents3.Label { text: full.local ? root.fmtTokens(full.local.today.cache_read) : ""; Layout.alignment: Qt.AlignRight }
                PlasmaComponents3.Label { text: full.local ? root.fmtTokens(full.local.week.cache_read) : ""; Layout.alignment: Qt.AlignRight }
                PlasmaComponents3.Label { text: i18n("Caché (escritura)") }
                PlasmaComponents3.Label { text: full.local ? root.fmtTokens(full.local.today.cache_write) : ""; Layout.alignment: Qt.AlignRight }
                PlasmaComponents3.Label { text: full.local ? root.fmtTokens(full.local.week.cache_write) : ""; Layout.alignment: Qt.AlignRight }
                PlasmaComponents3.Label { text: i18n("Total"); font.bold: true }
                PlasmaComponents3.Label { text: full.local ? root.fmtTokens(full.local.today.total) : ""; font.bold: true; Layout.alignment: Qt.AlignRight }
                PlasmaComponents3.Label { text: full.local ? root.fmtTokens(full.local.week.total) : ""; font.bold: true; Layout.alignment: Qt.AlignRight }
                PlasmaComponents3.Label { text: i18n("Respuestas") }
                PlasmaComponents3.Label { text: full.local ? full.local.today.messages : ""; Layout.alignment: Qt.AlignRight }
                PlasmaComponents3.Label { text: full.local ? full.local.week.messages : ""; Layout.alignment: Qt.AlignRight }
            }

            // Gráfico de barras de los últimos 7 días
            Item {
                id: chart
                visible: full.local !== null
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 5
                readonly property var days: full.local ? full.local.daily : []
                readonly property real maxTotal: {
                    let m = 1
                    for (const d of days) m = Math.max(m, d.total)
                    return m
                }

                RowLayout {
                    anchors.fill: parent
                    spacing: Kirigami.Units.smallSpacing

                    Repeater {
                        model: chart.days
                        delegate: ColumnLayout {
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 2

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: parent.width * 0.7
                                    height: Math.max(modelData.total > 0 ? 2 : 0, parent.height * modelData.total / chart.maxTotal)
                                    radius: 2
                                    color: index === chart.days.length - 1 ? Kirigami.Theme.highlightColor
                                                                           : Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.5)
                                }
                                HoverHandler { id: barHover }
                                PlasmaComponents3.ToolTip {
                                    visible: barHover.hovered
                                    text: modelData.date + ": " + root.fmtTokens(modelData.total) + " · " + i18n("%1 respuestas", modelData.messages)
                                }
                            }
                            PlasmaComponents3.Label {
                                Layout.alignment: Qt.AlignHCenter
                                text: Qt.formatDate(new Date(modelData.date + "T12:00:00"), "ddd")
                                font: Kirigami.Theme.smallFont
                                opacity: 0.7
                            }
                        }
                    }
                }
            }

            // Por modelo y por proyecto
            Repeater {
                model: [
                    { title: i18n("Por modelo (7 días)"), key: "by_model" },
                    { title: i18n("Por proyecto (7 días)"), key: "by_project" }
                ]
                delegate: ColumnLayout {
                    required property var modelData
                    readonly property var rows: full.local ? full.local[modelData.key] : []
                    visible: rows.length > 0
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.Heading { level: 5; text: modelData.title }
                    Repeater {
                        model: parent.rows
                        delegate: RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            PlasmaComponents3.Label {
                                text: modelData.name
                                Layout.fillWidth: true
                                elide: Text.ElideMiddle
                            }
                            PlasmaComponents3.Label {
                                text: root.fmtTokens(modelData.total)
                                opacity: 0.8
                            }
                        }
                    }
                }
            }

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                visible: root.stats !== null
                horizontalAlignment: Text.AlignRight
                font: Kirigami.Theme.smallFont
                opacity: 0.5
                text: root.stats ? i18n("Actualizado: %1", Qt.formatTime(new Date(root.stats.updated), "hh:mm")) : ""
            }
        }
    }
}
