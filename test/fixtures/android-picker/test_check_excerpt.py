# SPDX-License-Identifier: Apache-2.0
import contextlib
import io
import math
from pathlib import Path
import struct
import tempfile
import unittest
import wave

from check_excerpt import check


class TrimReceiptTest(unittest.TestCase):
    def test_checks_source_order_and_separate_channels(self):
        rate = 48000

        def second(left, right):
            return b"".join(
                struct.pack("<hh", *(int(1500 * math.sin(2 * math.pi * hz * i / rate))
                                     for hz in (left, right)))
                for i in range(rate)
            )

        opening, first, second_marker, closing = (
            second(*pair) for pair in ((360, 390), (440, 470), (540, 570), (640, 670))
        )
        swapped = second(470, 440) + second(570, 540)
        mono = second(440, 440) + second(540, 540)

        with tempfile.TemporaryDirectory() as root:
            path = str(Path(root) / "export.wav")

            def write(pcm):
                with wave.open(path, "wb") as wav:
                    wav.setparams((2, 2, rate, 0, "NONE", "not compressed"))
                    wav.writeframes(pcm)

            write(first + second_marker)
            with contextlib.redirect_stdout(io.StringIO()):
                check(path)
            for name, invalid in {
                "too early": opening + first,
                "too late": second_marker + closing,
                "reversed": second_marker + first,
                "swapped": swapped,
                "mono": mono,
                "short": first,
            }.items():
                with self.subTest(name=name):
                    write(invalid)
                    with self.assertRaises(SystemExit):
                        check(path)
