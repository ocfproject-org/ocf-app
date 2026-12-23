#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Offline synthetic research only. Reports candidates; not a playback component."""
from dataclasses import dataclass

import numpy as np


@dataclass(frozen=True)
class StereoCandidate:
    left_hz: float
    right_hz: float

    @property
    def offset_hz(self):
        return self.right_hz - self.left_hz


@dataclass(frozen=True)
class ModulationCandidate:
    channel: int
    carrier_hz: float
    sideband_hz: float
    estimated_depth: float


@dataclass(frozen=True)
class Evidence:
    stereo: tuple
    modulation: tuple
    ambiguous: bool = False


def peaks(spectrum, rate, count):
    bins = np.arange(1, len(spectrum) - 1)
    spacing = rate / count
    interior = bins[(bins * spacing >= 75) & (bins * spacing <= 700)]
    noise = np.median(spectrum[interior])
    threshold = max(noise * 18, np.max(spectrum[interior]) * 0.045, count * 0.0001)
    selected = interior[
        (spectrum[interior] > spectrum[interior - 1])
        & (spectrum[interior] > spectrum[interior + 1])
        & (spectrum[interior] >= threshold)
    ]
    if len(selected) > 24:
        return None
    result = []
    for k in selected:
        a, b, c = np.log(np.maximum(spectrum[k - 1:k + 2], 1e-20))
        correction = 0.5 * (a - c) / (a - 2 * b + c)
        result.append(((k + correction) * spacing, spectrum[k]))
    return result


def measure(stereo, rate):
    """Exactly one finite, contiguous 4-second normalized stereo frame."""
    if type(rate) is not int or rate not in (32000, 44100, 48000):
        raise ValueError("unsupported sample rate")
    x = np.asarray(stereo, dtype=np.float64)
    count = 4 * rate
    if x.shape != (count, 2) or not np.isfinite(x).all():
        raise ValueError("requires a contiguous four-second stereo frame")
    if np.max(np.abs(x)) >= 0.999:
        return Evidence((), (), True)  # clipping can create intermodulation
    if np.max(np.sqrt(np.mean(x * x, axis=0))) < 0.001:
        return Evidence((), ())
    window = np.hanning(count)
    weighted = x * window[:, None]
    spec = np.abs(np.fft.rfft(weighted, axis=0))
    left, right = [peaks(spec[:, i], rate, count) for i in range(2)]
    if left is None or right is None:
        return Evidence((), (), True)
    # Frequencies present in both channels are not binaural pair candidates.
    # More than one partner in the comparison band or a non-reciprocal match
    # is ambiguous rather than sufficient evidence.
    unmatched_left = [f for f, _ in left if all(abs(f - g) > 0.30 for g, _ in right)]
    unmatched_right = [f for f, _ in right if all(abs(f - g) > 0.30 for g, _ in left)]

    def nearby(f, opposite):
        return [g for g in opposite if 0.65 <= abs(f - g) <= 20]

    links = [(f, nearby(f, unmatched_right)) for f in unmatched_left]
    stereo_candidates = tuple(
        StereoCandidate(f, matches[0]) for f, matches in links
        if len(matches) == 1 and len(nearby(matches[0], unmatched_left)) == 1
    )
    ambiguous = any(
        len(matches) > 1 or (matches and len(nearby(matches[0], unmatched_left)) > 1)
        for _, matches in links
    )

    clock = np.arange(count) / rate
    modulation = []
    for chan, channel_peaks in enumerate((left, right)):
        if not channel_peaks:
            continue
        carrier, strength = max(channel_peaks, key=lambda p: p[1])
        neighbors = [(f, mag) for f, mag in channel_peaks
                     if 0.65 <= abs(f - carrier) <= 20 and 0.045 <= mag / strength <= 0.46]
        triples = [(a, b) for a, _ in neighbors for b, _ in neighbors
                   if a < carrier < b and abs((carrier - a) - (b - carrier)) <= 0.16]
        if len(triples) != 1:
            ambiguous |= len(triples) > 1
            continue
        low, high = triples[0]
        rate_hz = (high - low) / 2

        def proj(freq):
            return np.sum(weighted[:, chan] * np.exp(-2j * np.pi * freq * clock))

        # Symmetric sidebands, comparable magnitudes and coherent phase
        # support an AM candidate, but intentionality is not observable.
        below, center, above = [proj(f) for f in (carrier - rate_hz, carrier, carrier + rate_hz)]
        balance = abs(below) / max(abs(above), 1e-20)
        phase = np.angle(below * above / (center * center))
        if 0.68 <= balance <= 1.47 and abs(phase) <= 0.38:
            modulation.append(ModulationCandidate(
                chan, carrier, rate_hz, float((abs(below) + abs(above)) / abs(center))))
    return Evidence(stereo_candidates, tuple(modulation), ambiguous)


class Window:
    """Reset collection explicitly on seek, pause/resume or device change."""

    def __init__(self, rate):
        self.reset(rate)

    def reset(self, rate):
        if type(rate) is not int or rate not in (32000, 44100, 48000):
            raise ValueError("unsupported sample rate")
        self.rate = rate
        self._frames = np.empty((0, 2))

    def add(self, frames):
        frames = np.asarray(frames)
        if frames.ndim != 2 or frames.shape[1] != 2 or not np.isfinite(frames).all():
            raise ValueError("invalid stereo slice")
        count = self.rate * 4
        self._frames = np.concatenate(
            (self._frames[max(0, len(self._frames) + len(frames) - count):], frames[-count:]), axis=0
        )[-count:]
        if len(self._frames) < count:
            return None
        return measure(self._frames, self.rate)
