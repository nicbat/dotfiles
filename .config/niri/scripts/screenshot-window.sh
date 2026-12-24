#!/usr/bin/env bash
# Pick a native niri window, then annotate its capture in Satty.
set -euo pipefail

# Ignore repeated launches while a picker/editor is already open.
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/niri-window-screenshot-v2-${UID}.lock"
flock -n 9 || exit 0

# Escape or an empty selection must never capture the focused window instead.
if ! window_id=$(niri msg --json pick-window | jq -er '.id // empty'); then
    exit 0
fi
[[ "$window_id" =~ ^[0-9]+$ ]] || exit 0

capture_dir=$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/niri-window-screenshot.XXXXXX")
trap 'rm -rf -- "$capture_dir"' EXIT
capture_path="$capture_dir/window.png"
screenshot_dir="$HOME/Pictures/Screenshots"
mkdir -p "$screenshot_dir"

if ! niri msg action screenshot-window --id "$window_id" --path "$capture_path" --write-to-disk=true --show-pointer=false; then
    notify-send 'Window screenshot' 'Could not capture the selected window.'
    exit 1
fi

# Satty may launch a persistent clipboard process; keep the lock in this shell only.
satty 9>&- --filename "$capture_path" \
    --app-id org.satty.windowcapture \
    --title 'Window Screenshot' \
    --resize smart \
    --initial-tool arrow \
    --copy-command wl-copy \
    --output-filename "$screenshot_dir/Window-%Y-%m-%d_%H-%M-%S.png" \
    --actions-on-enter save-to-clipboard,save-to-file,exit \
    --actions-on-escape exit
