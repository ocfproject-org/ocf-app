#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Generate and verify original synthesized Quick Play FLAC loops.

Run from the repository root: python3 tool/generate-quickplay-ambience.py
Use --check to verify the committed audio without rewriting the files.
Python 3 and the FLAC CLI are required. No input recordings or network.
"""
import argparse
from array import array
import hashlib
import math
from pathlib import Path
import random
import subprocess
import sys

RATE = 48000
SPECS = (("rain", 12, 1783), ("ocean-surf", 20, 8217))
OUT = Path(__file__).resolve().parents[1] / "assets/ambience"


def db(value):
    return 20 * math.log10(max(value, 1e-12))


def lowpass(values, frequency):
    # Warm the state from the end of the same period before reading it again.
    # The minimum frequency is 45 Hz; 0.1 s is over 28 time constants.
    decay = math.exp(-math.tau * frequency / RATE)
    weight = 1 - decay
    state = 0.0
    for value in values[-4800:]:
        state = decay * state + weight * value
    result = array("f")
    for value in values:
        state = decay * state + weight * value
        result.append(state)
    return result


def noise(rng, frames):
    return array("f", (rng.uniform(-1, 1) for _ in range(frames)))


def rain(rng, frames):
    texture = noise(rng, frames)
    soft = lowpass(texture, 3800)
    mist = lowpass(texture, 470)
    channels = []
    for _ in range(2):
        detail = lowpass(noise(rng, frames), 4900)
        channels.append(array("f", (
            .72 * (hi - lo) + .36 * grit
            for hi, lo, grit in zip(soft, mist, detail)
        )))
    # Short, individually panned droplet taps on top of the continuous shower.
    # Wrap each transient around the seam instead of truncating it.
    for _ in range(360):
        start = rng.randrange(frames)
        length = rng.randrange(450, 1700)
        pan = rng.random()
        strength = rng.uniform(.035, .14)
        pitch = rng.uniform(920, 2900)
        for i in range(length):
            phase = i / length
            window = (1 - phase) ** 2 * min(1, i / 48)
            value = strength * window * (
                .58 * math.sin(math.tau * pitch * i / RATE)
                + .42 * rng.uniform(-1, 1)
            )
            channel_frame = (start + i) % frames
            channels[0][channel_frame] += value * (1 - pan)
            channels[1][channel_frame] += value * pan
    return channels


def surf(rng, frames):
    texture = noise(rng, frames)
    body = lowpass(texture, 270)
    sub = lowpass(texture, 45)
    foam = lowpass(texture, 2500)
    channels = []
    # Circular swells with different sizes and arrival times, plus quiet wash
    # between them. Foam follows each leading edge and ebbs more slowly.
    waves = ((.04, .82), (.35, 1.0), (.68, .90), (.87, .61))
    for side in (-1, 1):
        details = lowpass(noise(rng, frames), 2600)
        wash = array("f")
        for i in range(frames):
            t = i / frames
            swell = 0.0
            spray = 0.0
            for start, height in waves:
                delta = (t - start - side * .004 + .5) % 1 - .5
                span = .049 if delta < 0 else .073
                swell += height * math.exp(-.5 * (delta / span) ** 2)
                spray += height * math.exp(-.5 * ((delta - .02) / .048) ** 2)
            low = 1.75 * (body[i] - sub[i])
            hiss = .68 * (foam[i] - body[i]) + .48 * details[i]
            wash.append((.15 + .93 * swell) * low + (.14 + .48 * spray) * hiss)
        channels.append(wash)
    return channels


def synthesize(name, seconds, seed):
    frames = RATE * seconds
    rng = random.Random(seed)
    left, right = (rain if name == "rain" else surf)(rng, frames)
    avg_left = math.fsum(left) / frames
    avg_right = math.fsum(right) / frames
    centered = [
        array("f", (sample - mean for sample in channel))
        for channel, mean in ((left, avg_left), (right, avg_right))
    ]
    peak = max(abs(sample) for channel in centered for sample in channel)
    rms = math.sqrt(math.fsum(
        sample * sample for channel in centered for sample in channel
    ) / (2 * frames))
    gain = min(10 ** (-27 / 20) / rms, 10 ** (-13 / 20) / peak)
    pcm = array("h")
    for l, r in zip(*centered):
        # Twelve effective bits leave quantization far below this noise bed's
        # own floor and let lossless FLAC compact the four zero low bits.
        pcm.extend((16 * round(l * gain * 2047), 16 * round(r * gain * 2047)))
    if sys.byteorder != "little":
        pcm.byteswap()
    return pcm.tobytes()


def encode(path, pcm):
    subprocess.run([
        "flac", "--silent", "--force", "--verify", "--best", "--no-padding",
        "--no-seektable", "--force-raw-format", "--endian=little", "--sign=signed",
        "--channels=2", "--bps=16", f"--sample-rate={RATE}", f"--input-size={len(pcm)}",
        "-o", str(path), "-",
    ], input=pcm, check=True)


def verify(path, expected):
    header = path.read_bytes()[:26]
    if header[:8] != b'fLaC\x00\x00\x00\x22' and header[:8] != b'fLaC\x80\x00\x00\x22':
        raise ValueError(f"{path.name}: missing mandatory FLAC STREAMINFO")
    flags = int.from_bytes(header[18:26], 'big')
    identity = (flags >> 44, ((flags >> 41) & 7) + 1, ((flags >> 36) & 31) + 1,
                flags & ((1 << 36) - 1))
    if identity != (RATE, 2, 16, len(expected) // 4):
        raise ValueError(f"{path.name}: wrong FLAC sample rate, channel count, depth or length")
    raw = subprocess.check_output([
        "flac", "--silent", "--decode", "--stdout", "--force-raw-format",
        "--endian=little", "--sign=signed", str(path),
    ])
    if len(raw) != len(expected) or raw != expected:
        raise ValueError(f"{path.name}: decoded samples differ from deterministic synthesis")
    pcm = array("h")
    pcm.frombytes(raw)
    if sys.byteorder != "little":
        pcm.byteswap()
    left, right = pcm[::2], pcm[1::2]
    frames = len(left)
    square = [math.fsum(x*x for x in channel) for channel in (left, right)]
    correlation = math.fsum(x*y for x, y in zip(left, right)) / math.sqrt(
        square[0] * square[1]
    )
    peak = db(max(abs(x) for x in pcm) / 32768)
    rms = db(math.sqrt(sum(square) / len(pcm)) / 32768)
    seam_dc = []
    for channel in (left, right):
        window = channel[-4800:] + channel[:4800]
        local_steps = sorted(abs(b-a) for a, b in zip(window, window[1:]))
        # The wrap should be a normal-sized step compared with the surrounding
        # 200 ms, with no endpoint silence needed to conceal it.
        wrap = abs(channel[0] - channel[-1])
        p99 = local_steps[round(.99 * (len(local_steps) - 1))]
        dc = abs(math.fsum(channel) / frames) / 32768
        before = math.sqrt(math.fsum(x*x for x in channel[-4800:]) / 4800)
        after = math.sqrt(math.fsum(x*x for x in channel[:4800]) / 4800)
        if wrap > max(2, p99) or dc >= 1e-5 or abs(db(before / after)) > 1.5:
            raise ValueError(f"{path.name}: unexpected wrap or DC (wrap {wrap}, p99 {p99})")
        seam_dc.append(f"{wrap}/{p99} PCM, {db(dc):.1f} dBFS DC")
    if not (-31 <= rms <= -26 and peak <= -13 + .01 and .20 < correlation < .99):
        raise ValueError(f"{path.name}: unexpected levels or stereo correlation")
    if path.stat().st_size >= 2_000_000:
        raise ValueError(f"{path.name}: exceeds per-loop asset budget")
    print(f"{path.name}: {frames / RATE:g}s stereo {RATE} Hz, {path.stat().st_size:,} B, "
          f"peak {peak:.1f} dBFS, RMS {rms:.1f} dBFS, L/R corr {correlation:.3f}, "
          f"wrap-step/local p99 and DC L/R {seam_dc}, "
          f"sha256 {hashlib.sha256(path.read_bytes()).hexdigest()}")


def main():
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("--check", action="store_true")
    check = args.parse_args().check
    if not check:
        OUT.mkdir(parents=True, exist_ok=True)
    for name, seconds, seed in SPECS:
        path = OUT / f"{name}.flac"
        pcm = synthesize(name, seconds, seed)
        if not check:
            encode(path, pcm)
        verify(path, pcm)


if __name__ == "__main__":
    main()
