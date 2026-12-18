#!/bin/zsh
# Records the README demo GIF from the real app in scripted demo mode (Sources/FocusPad/Demo.swift):
# paused panel -> start timer -> log an interruption -> Sessions drawer -> Insights drawer -> close -> pause.
# FocusPad is quit first so nothing overlaps; the demo itself draws a plain backdrop, so the
# recording shows only the app. The raw capture is trimmed and converted to GIF with ffmpeg.
#
# Usage: tools/demo-gif.sh [out.gif]        (default: docs/images/demo.gif)
# Needs: ffmpeg (brew install ffmpeg), Screen Recording permission for the terminal.
# The trim values (0.9 s lead-in, 1.95 s start, 9.5 s length) match the scripted demo's timing.
set -euo pipefail
repo=${0:A:h:h}
app="$HOME/Applications/FocusPad.app/Contents/MacOS/FocusPad"
out=${1:-"$repo/docs/images/demo.gif"}
raw=/tmp/focuspad-demo.mov
store=/tmp/FocusPad-demo
palette=/tmp/focuspad-demo-palette.png
ffmpeg=${FFMPEG:-ffmpeg}

# Region (points, top-left origin) covering the default panel plus the 380 pt drawer on its left.
region_file=$(mktemp /tmp/focuspad-region.XXXXXX.swift)
cat > "$region_file" <<'SWIFT'
import AppKit
let screen = NSScreen.main!
let vf = screen.visibleFrame, sf = screen.frame
let w: CGFloat = 340, h: CGFloat = 420, dw: CGFloat = 380, dh: CGFloat = 536, m: CGFloat = 16
let px = vf.maxX - w - 20, py = vf.maxY - h - 20
let ex = px - dw, ey = (py + h) - dh
let left = ex - m, right = (px + w) + m
let top = (py + h) + m, bottom = ey - m
print("\(Int(left.rounded())),\(Int((sf.maxY - top).rounded())),\(Int((right - left).rounded())),\(Int((top - bottom).rounded()))")
SWIFT
region=$(swift "$region_file" 2>/dev/null)
rm -f "$region_file"

pkill -f "Applications/FocusPad.app/Contents/MacOS/FocusPad" 2>/dev/null || true
sleep 0.6
rm -rf "$store" "$raw"
mkdir -p "$store" "${out:h}"

# Record the region for 12.8 s; start the scripted demo 0.9 s in so the first frames are only backdrop.
screencapture -v -V12.8 -x -R "$region" "$raw" > /dev/null 2>&1 &
recorder=$!
sleep 0.9
APP_DEMO=1 "$app" --support-dir "$store" > /dev/null 2>&1 || true
wait "$recorder" || true
[[ -f "$raw" ]] || { echo "recording failed"; exit 1; }

# Trim settle/teardown frames, scale to 640 px, 15 fps, two-pass palette for a small crisp GIF.
"$ffmpeg" -y -v error -ss 1.95 -t 9.5 -i "$raw" \
  -vf "fps=15,scale=640:-1:flags=lanczos,palettegen=max_colors=220:stats_mode=diff" "$palette"
"$ffmpeg" -y -v error -ss 1.95 -t 9.5 -i "$raw" -i "$palette" \
  -lavfi "fps=15,scale=640:-1:flags=lanczos[x];[x][1:v]paletteuse=dither=sierra2_4a:diff_mode=rectangle" \
  -loop 0 "$out"
echo "wrote $out"
echo "note: FocusPad was quit for the recording; open ~/Applications/FocusPad.app to start it again."
