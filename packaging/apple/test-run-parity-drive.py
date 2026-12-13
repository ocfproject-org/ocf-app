#!/usr/bin/env python3
from contextlib import redirect_stdout
import io
import runpy
import sys
import unittest
from pathlib import Path

run = runpy.run_path(str(Path(__file__).with_name('run-parity-drive.py')))['run']


class DriverDeadlineTests(unittest.TestCase):
    def test_success_and_transfer_failure_keep_the_original_exit_status(self):
        for status in (0, 1):
            with self.subTest(status=status), redirect_stdout(io.StringIO()) as captured:
                code = run('pin', [sys.executable, '-c', f'raise SystemExit({status})'])
            self.assertEqual(code, status)
            self.assertIn(f'stage=exit phase=pin code={status}', captured.getvalue())
            self.assertNotIn('stage=timeout', captured.getvalue())

    def test_stuck_driver_is_distinct_from_a_transfer_failure(self):
        with redirect_stdout(io.StringIO()) as captured:
            code = run('cold', [sys.executable, '-c', 'import time; time.sleep(3)'],
                       deadline_seconds=0.1)
        self.assertEqual(code, 124)
        self.assertIn('stage=timeout phase=cold', captured.getvalue())
        self.assertNotIn('stage=exit', captured.getvalue())


if __name__ == '__main__':
    unittest.main()
