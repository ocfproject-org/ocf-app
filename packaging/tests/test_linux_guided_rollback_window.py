# SPDX-License-Identifier: Apache-2.0
from pathlib import Path
import runpy
import subprocess
import unittest

M = runpy.run_path(str(Path(__file__).resolve().parents[1] /
                       'test/linux-guided-rollback-window.py'))


class RollbackWindow(unittest.TestCase):
    def observe(self, rows='42\n', code=0, owner='123\n', title='OCF Preview\n'):
        calls = []

        def run(args, **kwargs):
            calls.append(args)
            self.assertEqual(kwargs, dict(capture_output=True, text=True, timeout=3))
            command = args[1]
            if command == 'search':
                self.assertEqual(args, ['xdotool', 'search', '--onlyvisible', '--all',
                                        '--pid', '123', '--name', '^OCF Preview$'])
                return subprocess.CompletedProcess(args, code, rows, '')
            if command == 'getwindowpid':
                self.assertEqual(args, ['xdotool', 'getwindowpid', '42'])
                return subprocess.CompletedProcess(args, 0, owner, '')
            self.assertEqual(args, ['xdotool', 'getwindowname', '42'])
            return subprocess.CompletedProcess(args, 0, title, '')

        return M['owned_window'](123, run), calls

    def test_exact_pid_title_and_visible_search(self):
        passed, calls = self.observe()
        self.assertTrue(passed)
        self.assertEqual(len(calls), 3)

    def test_no_window_waits_not_passes(self):
        passed, calls = self.observe(rows='', code=1)
        self.assertFalse(passed)
        self.assertEqual(len(calls), 1)

    def test_wrong_pid_or_title_rejected(self):
        for opts in ({'owner': '999\n'}, {'title': 'OCF Preview clone\n'}):
            with self.assertRaises(RuntimeError):
                self.observe(**opts)

    def test_ambiguous_or_unexpected_search_rejected(self):
        for opts in ({'rows': '42\n43\n'}, {'rows': 'foreign\n'},
                     {'rows': '', 'code': 2}, {'rows': '42\n', 'code': 1}):
            with self.assertRaises(RuntimeError):
                self.observe(**opts)

    def test_window_timeout_and_exited_app_are_not_passes(self):
        class Proc:
            pid = 123
            def poll(self):
                return None

        with self.assertRaisesRegex(RuntimeError, 'owned-window-timeout'):
            ticks = iter((0, 1, 61))
            M['wait_for_window'](Proc(), observe=lambda _: False,
                                 clock=lambda: next(ticks), sleep=lambda _: None)

        class Exited(Proc):
            def poll(self):
                return 1

        with self.assertRaisesRegex(RuntimeError, 'app-exited-before'):
            M['wait_for_window'](Exited(), observe=lambda _: True, clock=lambda: 0)

        class ExitedAfter(Proc):
            polls = iter((None, 1))
            def poll(self):
                return next(self.polls)

        with self.assertRaisesRegex(RuntimeError, 'app-exited-after'):
            M['wait_for_window'](ExitedAfter(), observe=lambda _: True, clock=lambda: 0)


if __name__ == '__main__':
    unittest.main()
