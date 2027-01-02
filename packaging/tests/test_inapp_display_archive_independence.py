# SPDX-License-Identifier: Apache-2.0
"""Display-only change cannot shorten the shared frozen/Play history."""
from pathlib import Path
import sys
import unittest

PACKAGING = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PACKAGING / 'play'))
sys.path.insert(0, str(PACKAGING))
import test_cumulative_notes as fixture
from bundled_history_snapshot import freeze_bundled_changelog, replay_bundled_changelog
from release_plan_receipt import frozen_plan
from publisher import Hold


class DisplayArchiveIndependence(unittest.TestCase):
    def test_old_applicable_play_note_survives_full_frozen_archive(self):
        case = fixture.CumulativeNotesTests()
        case.setUp()
        case.prior = {'build': 190, 'source': 'a' * 40}
        case.c = {'build': 311, 'version': '0.1.0-alpha.311'}
        old = case.add_tv(191)
        for build in range(192, 312):
            case.add(build)
        full = '\n'.join(row.markdown for row in reversed(case.rows)).encode()
        _, plan = frozen_plan('v0.1.0-alpha.311', 'b' * 40, None,
                              lambda: 'a' * 40, lambda _: (b'Public', full))
        saved = freeze_bundled_changelog(full, plan)
        replayed = replay_bundled_changelog(f'Public\n\n{plan}\n{saved}\n', plan)
        self.assertEqual(replayed, full)
        notes, projection, kind = case.plan(raw=replayed)
        self.assertEqual(kind, 'source-bound-cumulative-complete')
        self.assertEqual(projection['selected'], [{'version': old, 'index': 2}])
        self.assertEqual(len(projection['chapters']), 121)
        self.assertTrue(all(0 < len(row['text']) <= 500 for row in notes))
        # Precisely why the 100-entry display must never affect frozen inputs.
        trimmed = '\n'.join(row.markdown for row in reversed(case.rows[-100:])).encode()
        with self.assertRaisesRegex(Hold, 'missing or differs'):
            case.plan(raw=trimmed)
