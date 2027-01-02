#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# The held proof builds a single application executable, not a preview stub.
set -euo pipefail
app="${1:?Actual app bundle}"
receipt="${2:?Export receipt}"
binary="$app/OCFTVProduct"
: > "$receipt"
fail() { printf '%s\n' "$*" | tee -a "$receipt" >&2; exit 1; }
[[ -s "$binary" && -f "$binary" && ! -L "$binary" ]] || fail "Missing/empty actual app executable"
[[ ! -e "$app/OCFTVProduct.debug.dylib" && ! -e "$app/__preview.dylib" ]] || fail "Unexpected split debug/preview executable; use ENABLE_DEBUG_DYLIB=NO"
symbols="$(nm -gU "$binary")" || fail "nm could not read actual executable"
for symbol in ocf_play_recording ocf_track_seek ocf_play_guided_visual_mix_v1 ocf_guided_visual_mix_gain_v1; do
  export_line="$(grep -E "[[:space:]]_${symbol}$" <<< "$symbols")" || fail "Missing actual executable export: $symbol"
  printf '%s\n' "$export_line" >> "$receipt"
done
