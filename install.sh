#!/usr/bin/env bash
# Instala o actualiza el widget "Uso de Claude" para el usuario actual (Plasma 6).
set -euo pipefail
cd "$(dirname "$0")"
ID="local.claudeusage"
chmod +x package/contents/code/claude_usage.py
if kpackagetool6 --type Plasma/Applet --list 2>/dev/null | grep -qx "$ID"; then
    kpackagetool6 --type Plasma/Applet --upgrade package
    echo "Widget actualizado. Si no ves los cambios: plasmashell --replace & disown"
else
    kpackagetool6 --type Plasma/Applet --install package
    echo "Widget instalado. Clic derecho en el panel → Añadir elementos gráficos → 'Uso de Claude'."
fi
