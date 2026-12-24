#!/usr/bin/env bash
# One highlighted click-or-drag picker, followed by Satty annotation.
set -euo pipefail
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/niri-smart-annotate-${UID}.lock"
flock -n 9 || exit 0
capture_dir=$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/niri-smart-annotate.XXXXXX")
trap 'rm -rf -- "$capture_dir"' EXIT
capture_path="$capture_dir/capture.png"

# Cancellation must not launch an empty editor or copy an empty image.
if ! /home/nicbat/.config/niri/scripts/screenshot-capture.sh --output "$capture_path" --no-notify 9>&-; then
    exit 0
fi
[[ -s "$capture_path" ]] || exit 0
mkdir -p "$HOME/Pictures/Screenshots"

# Keep background clipboard processes from inheriting our single-instance lock.
satty 9>&- --filename "$capture_path" \
    --app-id org.satty.windowcapture \
    --title 'Screenshot' \
    --resize smart \
    --initial-tool arrow \
    --copy-command wl-copy \
    --output-filename "$HOME/Pictures/Screenshots/Screenshot-%Y-%m-%d_%H-%M-%S.png" \
    --actions-on-enter save-to-clipboard,save-to-file,exit \
    --actions-on-escape exit
