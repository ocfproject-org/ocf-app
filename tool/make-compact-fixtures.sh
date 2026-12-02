#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Synthetic data only. ffmpeg is a test/development tool, not an app dependency.
set -euo pipefail
if [[ "$#" != 1 ]]; then
  echo "usage: $0 TEST_OUTPUT_DIRECTORY" >&2
  exit 2
fi
out=$1
mkdir -p "$out"
noise() {
  ffmpeg -nostdin -loglevel error -n -f lavfi \
    -i "anoisesrc=r=48000:d=$1:a=0.125:s=$2" \
    -af "pan=stereo|c0=c0|c1=$3*c0" -sample_fmt s16 \
    -compression_level 0 "$out/$4"
}
noise 20 32 -0.44 demo.flac
if [[ ${OCF_TEST_LONG_COMPACT:-0} == 1 ]]; then
  noise 3600 42 -0.83 hour.flac
fi
ffmpeg -nostdin -loglevel error -n -f lavfi \
  -i 'sine=f=401:r=44100:d=15' -ac 2 "$out/resampled.wav"
ffmpeg -nostdin -loglevel error -n -f lavfi \
  -i 'anullsrc=r=48000:cl=stereo:d=20' -c:a flac "$out/tiny.flac"
