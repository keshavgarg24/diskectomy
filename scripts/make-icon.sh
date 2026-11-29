#!/usr/bin/env bash
# Renders packaging/AppIcon.icns from the SVG sources. Needs rsvg-convert (brew install librsvg).
set -euo pipefail
cd "$(dirname "$0")/../packaging"
set_dir="$(mktemp -d)/AppIcon.iconset"; mkdir -p "$set_dir"
for size in 16 32 128 256 512; do
  for scale in 1 2; do
    px=$((size * scale)); source=logo/icon.svg; [ "$px" -le 64 ] && source=logo/icon-small.svg
    suffix=""; [ "$scale" -eq 2 ] && suffix="@2x"
    rsvg-convert -w "$px" -h "$px" "$source" -o "$set_dir/icon_${size}x${size}${suffix}.png"
  done
done
iconutil -c icns "$set_dir" -o AppIcon.icns
rsvg-convert -w 1024 -h 1024 logo/icon.svg -o logo/icon-1024.png
echo "→ packaging/AppIcon.icns"
