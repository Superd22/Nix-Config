#!/usr/bin/env bash
# Renders an annotation HTML page to a PNG at 2x, cropped to the page's real height.
# Usage: render.sh <page.html> <out.png> [width=1440]
set -euo pipefail
html="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
out="$2"
width="${3:-1440}"
chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
[ -x "$chrome" ] || { echo "Chrome not found at $chrome" >&2; exit 1; }
common=(--headless=new --disable-gpu --hide-scrollbars --virtual-time-budget=5000)

# Pass 1: measure. The template writes its height into <html data-h>.
height=$("$chrome" "${common[@]}" --window-size="$width,1000" --dump-dom "file://$html" 2>/dev/null \
  | grep -oE 'data-h="[0-9]+"' | head -1 | grep -oE '[0-9]+' || true)
[ -n "$height" ] || { echo "No data-h on <html>; is the page built from assets/annotate-template.html?" >&2; exit 1; }

# Pass 2: shoot at that height.
"$chrome" "${common[@]}" --force-device-scale-factor=2 --window-size="$width,$height" \
  --screenshot="$out" "file://$html" 2>/dev/null
echo "$out ${width}x${height} @2x"
