# SPDX-License-Identifier: Apache-2.0
"""Check the exact source corpus behind the private Guide cue projection."""
import json
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]


class PrivateGuideDisplayCuesTest(unittest.TestCase):
    def test_exact_order_and_all_visible_embedded_mentions(self):
        guide = json.loads((ROOT / 'assets/catalog/function-guides.json').read_text())
        template = (ROOT / 'tool/private_guide_preview.dart.in').read_text()
        mentions = dict(re.findall(r"'(Plus [^']+)': '(OCF-CMD-[^']+)'", template))
        self.assertEqual(len(mentions), 8)
        commands = {
            row['command_id']: row['cue']
            for function in guide['guides'].values()
            for row in function['commands']
        }
        self.assertEqual(guide['preparation'],
                         'Complete Preparation Learning before using any OCF function. '
                         'Only people who have already learned the official Human Plus '
                         'preparation track may skip it.')
        for cue, command_id in mentions.items():
            self.assertEqual(commands[command_id], cue)
        for locale in ('es', 'pt-BR'):
            with self.subTest(locale=locale):
                def pack(prefix):
                    return json.loads((ROOT / 'assets/catalog/function-locales-draft'
                                       / f'{prefix}-{locale}.json').read_text())
                browse = json.loads((ROOT / 'localization/browse-cue-drafts'
                                     / f'browse-cues-{locale}.json').read_text())['functions']
                self.assertEqual(browse.keys(), guide['guides'].keys())
                for function_id, rows in browse.items():
                    expected = [row['command_id']
                                for row in guide['guides'][function_id]['commands']]
                    if function_id == 'OCF-FND-001':
                        expected.append('OCF-CMD-FND-001-ACCESS-CLOSE')
                    self.assertEqual([row['command_id'] for row in rows], expected)
                cues = {row['command_id']: row['cue']
                        for rows in browse.values() for row in rows}
                strings = [pair['translation'] for row in pack('cue-prose')['commands']
                           for pair in row['text'].values()]
                strings += [row['translation'] for row in pack('guide-supplement')['fields']]
                pattern = re.compile(r'\b(?:' + '|'.join(map(re.escape, mentions)) + r')\b')
                changed = [pattern.sub(lambda m: cues[mentions[m[0]]], value)
                           for value in strings if 'Plus ' in value]
                self.assertEqual(len(changed), 10)
                self.assertTrue(all('Plus ' not in value for value in changed))


if __name__ == '__main__':
    unittest.main()
