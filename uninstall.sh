#!/usr/bin/env bash
set -euo pipefail
kpackagetool6 --type Plasma/Applet --remove local.claudeusage
rm -rf "${XDG_CACHE_HOME:-$HOME/.cache}/claude-usage-widget"
echo "Widget desinstalado."
