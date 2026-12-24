#!/usr/bin/env bash
# Point the Herdr app at the Noctalia palette matching the current dark/light mode.
# Runs from Noctalia's theme_mode_changed hook and after herdr-app templates render.
# Quiet no-op when the Herdr window isn't running.
set -uo pipefail

mode="${NOCTALIA_THEME_MODE:-$(noctalia msg theme-mode-get 2>/dev/null)}"
case "$mode" in
dark | light) ;;
*) exit 0 ;;
esac

herdr-app do app.theme --name "noctalia-$mode" >/dev/null 2>&1 || true
exit 0
