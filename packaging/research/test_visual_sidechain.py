# SPDX-License-Identifier: Apache-2.0
import importlib.util
from pathlib import Path
import unittest

import numpy as np

spec = importlib.util.spec_from_file_location("visual_sidechain", Path(__file__).with_name("visual-sidechain.py"))
model = importlib.util.module_from_spec(spec)
spec.loader.exec_module(model)


def timeline(rate):
    return np.arange(rate * 4) / rate


def tone(t, hz, phase=0, gain=0.2):
    return gain * np.cos(2 * np.pi * hz * t + phase)


def pair(rate, left=195.12, right=199.87):
    t = timeline(rate)
    return np.column_stack((tone(t, left, 0.8), tone(t, right, 2.1)))


class SidechainResearchTest(unittest.TestCase):
    def test_separate_channels_report_signed_offsets_at_supported_rates(self):
        for rate in (32000, 44100, 48000):
            with self.subTest(rate=rate):
                x = pair(rate)
                for samples, offset in [(x, 4.75), (x[:, ::-1], -4.75)]:
                    report = model.measure(samples, rate)
                    self.assertEqual(len(report.stereo), 1)
                    self.assertAlmostEqual(report.stereo[0].offset_hz, offset, delta=0.06)
                    self.assertFalse(report.modulation)
                    self.assertFalse(report.ambiguous)

    def test_exact_same_frequency_ignores_phase_inverted_mono_and_gain(self):
        t = timeline(48000)
        x = np.column_stack((tone(t, 223.7), tone(t, 223.7, np.pi, 0.13)))
        report = model.measure(x, 48000)
        self.assertFalse(report.stereo)
        self.assertFalse(report.modulation)

    def test_modulation_am_depth_and_phase_positive_control_negative_control(self):
        t = timeline(48000)
        am = tone(t, 262.12, 0.9) * (1 + 0.5 * np.cos(2 * np.pi * 3.75 * t - 1.7))
        x = np.column_stack((am, tone(t, 400.97)))
        result = model.measure(x, 48000)
        self.assertEqual(len(result.modulation), 1)
        self.assertAlmostEqual(result.modulation[0].carrier_hz, 262.12, delta=0.06)
        self.assertAlmostEqual(result.modulation[0].sideband_hz, 3.75, delta=0.06)
        self.assertAlmostEqual(result.modulation[0].estimated_depth, 0.5, delta=0.04)
        # Same sideband magnitudes, but inverted upper phase: not coherent AM.
        x[:, 0] = tone(t, 262.12) + tone(t, 258.37, gain=0.05) - tone(t, 265.87, gain=0.05)
        self.assertFalse(model.measure(x, 48000).modulation)

    def test_noise_silence_multiple_and_ambiguous_pairs(self):
        t = timeline(48000)
        rng = np.random.default_rng(8409)
        for x in (np.zeros((len(t), 2)), rng.normal(0, 0.025, (len(t), 2))):
            result = model.measure(x, 48000)
            self.assertFalse(result.stereo)
            self.assertFalse(result.modulation)
        x = pair(48000)
        x += pair(48000, 312.7, 321.44)
        self.assertEqual(len(model.measure(x, 48000).stereo), 2)
        x[:, 1] += tone(t, 203.12, 0.4, 0.13)
        result = model.measure(x, 48000)
        self.assertTrue(result.ambiguous)
        self.assertEqual(len(result.stereo), 1)
        self.assertAlmostEqual(result.stereo[0].offset_hz, 8.74, delta=0.06)

    def test_windows_require_reset_after_discontinuity_and_rate_change(self):
        rate = 48000
        streaming = model.Window(rate)
        x = pair(rate)
        self.assertIsNone(streaming.add(x[:rate * 3]))
        streaming.reset(rate)
        self.assertIsNone(streaming.add(x[rate * 3:]))
        self.assertIsNotNone(streaming.add(x[:rate * 3]))
        streaming.reset(44100)
        y = pair(44100)
        self.assertIsNone(streaming.add(y[:44100]))
        self.assertAlmostEqual(streaming.add(y[44100:]).stereo[0].offset_hz, 4.75, delta=0.06)
        with self.assertRaises(ValueError):
            model.measure(y, 96000)
        with self.assertRaises(ValueError):
            model.measure(y[:-1], 44100)
        y[5, 0] = np.nan
        with self.assertRaises(ValueError):
            model.measure(y, 44100)


if __name__ == "__main__":
    unittest.main()
