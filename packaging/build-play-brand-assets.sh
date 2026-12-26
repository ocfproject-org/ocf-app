#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
if [[ $# != 2 ]]; then
  echo "Usage: $0 /path/to/ocf-cosmic-path-brand-kit-v1 NEW_OUTPUT_DIRECTORY" >&2
  exit 2
fi
kit=$1/png
out=$2
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
test -s "$root/assets/branding/ocf-app-icon-full-1024.png"
test -s "$kit/ocf-primary-dark-1600x600.png"
mkdir -- "$out" # refuse to overwrite another asset set
icon="$out/OCF-Play-App-Icon-512x512.png"
graphic="$out/OCF-Play-Feature-Graphic-1024x500.png"
convert "$root/assets/branding/ocf-app-icon-full-1024.png" -filter Lanczos -resize 512x512 -strip "PNG32:$icon"
# Retain the full original composition and aspect ratio; fill Play's
# extra vertical canvas using the original dark background edge pixels.
convert "$kit/ocf-primary-dark-1600x600.png" -resize 1024x \
  -background '#0c132d' -alpha remove -alpha off -virtual-pixel edge \
  -define distort:viewport=1024x500+0-58 -distort SRT 0 +repage -strip "PNG24:$graphic"
test "$(identify -format '%wx%h %z %[channels]' "$icon")" = '512x512 8 srgba'
test "$(identify -format '%wx%h %z %[channels]' "$graphic")" = '1024x500 8 srgb'
test "$(wc -c < "$icon")" -le 1048576
(cd "$out" && sha256sum -- ./*.png > SHA256SUMS.txt)
