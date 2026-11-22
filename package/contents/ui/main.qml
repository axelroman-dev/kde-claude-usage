import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    property var stats: null
    property bool loading: false
    property string lastError: ""

    readonly property string scriptPath: Qt.resolvedUrl("../code/claude_usage.py").toString().replace(/^file:\/\//, "")
    readonly property var limits: (stats && stats.subscription && stats.subscription.limits) ? stats.subscription.limits : []

    // Límite que se muestra en el panel según la configuración
    readonly property var panelLimit: {
        if (limits.length === 0) return null
        const mode = Plasmoid.configuration.panelLimit
        if (mode === "max") {
            let best = limits[0]
            for (const l of limits) if (l.percent > best.percent) best = l
            return best
        }
        for (const l of limits) if (l.group === mode || l.kind === mode) return l
        return limits[0]
    }

    function severityColor(percent) {
        if (percent >= 90) return Kirigami.Theme.negativeTextColor
        if (percent >= 70) return Kirigami.Theme.neutralTextColor
        return Kirigami.Theme.positiveTextColor
    }

    function fmtTokens(n) {
        if (n === undefined || n === null) return "–"
        if (n >= 1e9) return (n / 1e9).toFixed(2) + " B"
        if (n >= 1e6) return (n / 1e6).toFixed(1) + " M"
        if (n >= 1e3) return (n / 1e3).toFixed(1) + " k"
        return String(n)
    }

    function fmtReset(iso) {
        if (!iso) return ""
        const diff = (new Date(iso).getTime() - Date.now()) / 1000
        if (diff <= 0) return i18n("se reinicia ahora")
        const d = Math.floor(diff / 86400)
        const h = Math.floor((diff % 86400) / 3600)
        const m = Math.floor((diff % 3600) / 60)
        let s = d > 0 ? i18n("%1 d %2 h", d, h) : (h > 0 ? i18n("%1 h %2 min", h, m) : i18n("%1 min", m))
        return i18n("se reinicia en %1", s)
    }

    function refresh(force) {
        if (loading) return
        loading = true
        let cmd = "'" + Plasmoid.configuration.pythonPath + "' '" + scriptPath + "'"
        cmd += " --min-interval " + Math.max(60, Plasmoid.configuration.refreshMinutes * 60 - 30)
        if (force) cmd += " --force"
        if (!Plasmoid.configuration.useRemote) cmd += " --no-remote"
        executable.connectSource(cmd)
    }

    P5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => {
            disconnectSource(sourceName)
            root.loading = false
            const out = data["stdout"] || ""
            try {
                root.stats = JSON.parse(out)
                root.lastError = ""
            } catch (e) {
                root.lastError = (data["stderr"] || "").trim() || i18n("No se pudo leer la salida del script")
            }
        }
    }

    Timer {
        interval: Math.max(1, Plasmoid.configuration.refreshMinutes) * 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh(false)
    }

    // Re-render de las cuentas regresivas cada minuto
    property int tick: 0
    Timer {
        interval: 60000; running: true; repeat: true
        onTriggered: root.tick++
    }

    onExpandedChanged: if (expanded) refresh(false)

    toolTipMainText: i18n("Uso de Claude")
    toolTipSubText: {
        tick
        if (limits.length === 0) return lastError || i18n("Sin datos de la suscripción")
        return limits.map(l => l.label + ": " + Math.round(l.percent) + "% · " + fmtReset(l.resets_at)).join("\n")
    }

    Plasmoid.icon: "utilities-system-monitor"
    Plasmoid.status: (panelLimit && panelLimit.percent >= 90) ? PlasmaCore.Types.NeedsAttentionStatus : PlasmaCore.Types.ActiveStatus

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Actualizar ahora")
            icon.name: "view-refresh"
            onTriggered: root.refresh(true)
        },
        PlasmaCore.Action {
            text: i18n("Abrir uso en claude.ai")
            icon.name: "internet-web-browser"
            onTriggered: Qt.openUrlExternally("https://claude.ai/settings/usage")
        }
    ]

    compactRepresentation: CompactRepresentation {}
    fullRepresentation: FullRepresentation {}
}
