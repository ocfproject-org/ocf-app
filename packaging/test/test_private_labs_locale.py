# SPDX-License-Identifier: Apache-2.0
import copy
import runpy
import unittest
from pathlib import Path

ROOT=Path(__file__).resolve().parents[2]
GATE=runpy.run_path(str(ROOT/'packaging/regular-locale-payload.py'))
PINS=GATE['load_pins']()

class PrivateLabsLocaleTest(unittest.TestCase):
    def test_exact_channel_and_distinct_version_code(self):
        expected=GATE['receipt'](PINS,'private-labs','a'*40,'0.1.0-labs.11',5011)
        self.assertEqual(expected['package'],'org.ocfproject.ocf.labs')
        self.assertEqual(expected['locales'],['es','pt-BR','fr'])
        self.assertEqual(len(expected['english']),5)
        self.assertEqual(len(expected['localized']),25)
        self.assertFalse(expected['official_localized_audio_available'])
        for channel,version,code in [('private-labs','0.1.0-alpha.284',5011),('private-labs','0.1.0-labs.11',5010),('github-preview','0.1.0-labs.11',5011),('play','0.1.0-labs.11',5011),('private-labs','0.1.0-labs.11',2284)]:
            with self.subTest(channel=channel,version=version,code=code), self.assertRaises(ValueError):
                GATE['receipt'](PINS,channel,'a'*40,version,code)
        preview=GATE['receipt'](PINS,'github-preview','a'*40,'0.1.0-alpha.284',2284)
        play=GATE['receipt'](PINS,'play','a'*40,'0.1.0-alpha.284',284)
        self.assertEqual(preview['package'],'org.ocfproject.ocf.preview');self.assertEqual(play['package'],'org.ocfproject.ocf')
        self.assertEqual(expected['english'],preview['english']);self.assertEqual(expected['localized'],play['localized'])

    def test_partial_pins_rejected(self):
        incomplete=copy.deepcopy(PINS);incomplete['localized'].pop(next(iter(incomplete['localized'])))
        with self.assertRaises(ValueError):GATE['receipt'](incomplete,'private-labs','a'*40,'0.1.0-labs.11',5011)

if __name__=='__main__':unittest.main()
