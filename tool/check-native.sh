#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
out=${1:-.m1-local/stream-fixtures}
mkdir -p "$out"
python3 - "$out" <<'PY'
from math import sin, tau
from pathlib import Path
import struct, sys, wave
folder = Path(sys.argv[1])
with wave.open(str(folder / 'test.wav'), 'wb') as w:
    w.setparams((2, 2, 48000, 0, 'NONE', 'not compressed'))
    w.writeframes(b''.join(struct.pack('<hh',
        round(32767*.1*sin(tau*503*i/48000+.3)),
        round(32767*.1*sin(tau*509*i/48000-.2))) for i in range(48000)))
(folder / 'bad.wav').write_bytes(b'not audio\n')
PY
ffmpeg -nostdin -hide_banner -loglevel error -y -i "$out/test.wav" "$out/test.flac"
ffmpeg -nostdin -hide_banner -loglevel error -y -i "$out/test.wav" -codec:a libmp3lame -b:a 320k "$out/test.mp3"
cxx=${CXX:-g++}
for check in session_clock mixer pcm_queue; do
  "$cxx" -std=c++17 -O2 -Wall -Wextra -Werror -pthread "native/tests/${check}_test.cpp" -o "$out/${check}_test"
  "$out/${check}_test"
done
"$cxx" -std=c++17 -O2 -pthread native/engine.cpp native/tests/stream_test.cpp -ldl -lm -o "$out/stream_test"
timeout 20 "$out/stream_test" "$out"/test.{wav,flac,mp3} "$out/bad.wav"
"$cxx" -std=c++17 -O2 -pthread native/engine.cpp native/tests/recorder_test.cpp -ldl -lm -o "$out/recorder_test"
timeout 20 "$out/recorder_test" "$out/recorded-fixture.wav"
"$cxx" -std=c++17 -O2 -pthread native/engine.cpp native/tests/timeline_test.cpp -ldl -lm -o "$out/timeline_test"
timeout 45 "$out/timeline_test" "$out"
"$cxx" -std=c++17 -O2 -pthread native/engine.cpp native/clip.cpp native/tests/timeline_window_test.cpp -ldl -lm -o "$out/timeline_window_test"
timeout 45 "$out/timeline_window_test" "$out"
"$cxx" -std=c++17 -O2 -pthread native/engine.cpp native/tests/timeline_sweep_test.cpp -ldl -lm -o "$out/timeline_sweep_test"
timeout 45 "$out/timeline_sweep_test" "$out/test.wav" "$out/timeline-b.wav" assets/focus/focus-{up,down}.flac
"$cxx" -std=c++17 -O2 -pthread native/engine.cpp native/tests/timeline_c1_test.cpp -ldl -lm -o "$out/timeline_c1_test"
timeout 45 "$out/timeline_c1_test" "$out/test.wav" assets/focus/focus-up.flac
"$cxx" -std=c++17 -O2 -pthread native/engine.cpp native/tests/timeline_seek_test.cpp -ldl -lm -o "$out/timeline_seek_test"
timeout 45 "$out/timeline_seek_test" "$out/test.wav" "$out/timeline-b.wav" assets/focus/focus-up.flac
ffmpeg -nostdin -hide_banner -loglevel error -y -f lavfi -i 'aevalsrc=0.1*sin(2*PI*607*t)|0.08*sin(2*PI*613*t):s=48000:d=1' "$out/join-second.flac"
"$cxx" -std=c++17 -O2 -pthread native/engine.cpp native/tests/timeline_bed_join_test.cpp -ldl -lm -o "$out/timeline_bed_join_test"
timeout 45 "$out/timeline_bed_join_test" "$out/test.wav" "$out/join-second.flac" "$out/timeline-b.wav" assets/focus/focus-down.flac
"$cxx" -std=c++17 -O2 -pthread native/engine.cpp native/tests/timeline_render_test.cpp -ldl -lm -o "$out/timeline_render_test"
timeout 45 "$out/timeline_render_test" "$out/test.wav" "$out/join-second.flac" assets/focus/focus-up.flac
"$cxx" -std=c++17 -O2 -pthread native/engine.cpp native/tests/timeline_join_duration_test.cpp -ldl -lm -o "$out/timeline_join_duration_test"
timeout 45 "$out/timeline_join_duration_test" assets/focus/focus-{up,down}.flac
"$cxx" -std=c++17 -O2 -pthread native/engine.cpp native/tests/timeline_ambience_test.cpp -ldl -lm -o "$out/timeline_ambience_test"
timeout 120 "$out/timeline_ambience_test" assets/ambience/rain.flac assets/ambience/ocean-surf.flac assets/ambience/rain-field-v1.flac assets/ambience/ocean-field-v1.flac assets/ambience/sea-field-v1.flac

"$cxx" -std=c++17 -O2 -pthread native/tests/timeline_interval_cue_test.cpp -ldl -lm -o "$out/timeline_interval_cue_test"
"$out/timeline_interval_cue_test" "$out"
"$cxx" -std=c++17 -O2 -pthread native/tests/timeline_end_fade_test.cpp -ldl -lm -o "$out/timeline_end_fade_test"
timeout 30 "$out/timeline_end_fade_test" "$out"

"$cxx" -std=c++17 -O2 -pthread native/engine.cpp native/tests/timeline_placement_join_test.cpp -ldl -lm -o "$out/timeline_placement_join_test"
timeout 90 "$out/timeline_placement_join_test" "$out"
