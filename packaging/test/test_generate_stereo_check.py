# SPDX-License-Identifier: Apache-2.0
import math
from pathlib import Path
import runpy
import struct
import tempfile
import unittest
import wave


ROOT = Path(__file__).resolve().parents[2]
SOURCE = runpy.run_path(str(ROOT / "packaging/generate-stereo-check.py"))


class StereoCheckAssets(unittest.TestCase):
    def test_regenerated_tones_are_balanced_with_exactly_silent_opposite_channels(self):
        targets = []
        with tempfile.TemporaryDirectory() as scratch:
            SOURCE["generate"](Path(scratch))
            for index, side in enumerate(("left", "right")):
                name = f"stereo-check-{side}.wav"
                path = ROOT / "assets/starter" / name
                self.assertEqual(path.read_bytes(), (Path(scratch) / name).read_bytes())
                with wave.open(str(path), "rb") as wav:
                    self.assertEqual((wav.getnchannels(), wav.getsampwidth(), wav.getframerate()),
                                     (2, 2, 48000))
                    self.assertEqual(wav.getnframes(), 34560)
                    frames = tuple(struct.iter_unpack("<hh", wav.readframes(wav.getnframes())))
                self.assertTrue(all(frame[1 - index] == 0 for frame in frames))
                samples = [frame[index] for frame in frames]
                targets.append(samples)
                self.assertEqual((samples[0], samples[-1]), (0, 0))
                peak = max(map(abs, samples))
                self.assertGreater(peak, 4000)
                self.assertLessEqual(peak, 4096)
                rms = math.sqrt(sum(x * x for x in samples) / len(samples))
                self.assertGreater(rms, 2500)
            self.assertEqual(targets[0], targets[1])
