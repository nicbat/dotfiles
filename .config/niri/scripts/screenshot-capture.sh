#!/usr/bin/env bash
# Noctalia popups confuse Latchshot's stock-niri window-edge reconstruction.
# Dismiss only the visible popups, keeping notifications in their history.
set -euo pipefail

if layers=$(niri msg --json layers 2>/dev/null); then
    if jq -e 'any(.[]; .namespace == "noctalia-notification")' <<<"$layers" >/dev/null; then
        noctalia msg notification-clear-active >/dev/null 2>&1 || true
    fi
    # Wait for Noctalia's exit animation and deferred layer removal.
    # Leave notification settings, including Do Not Disturb, unchanged.
    for ((attempt=0; attempt<30; attempt++)); do
        layers=$(niri msg --json layers 2>/dev/null) || break
        if ! jq -e 'any(.[]; .namespace == "noctalia-notification")' <<<"$layers" >/dev/null; then
            break
        fi
        sleep 0.05
    done
fi
exec /usr/bin/latchshot "$@"
