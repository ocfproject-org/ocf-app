# SPDX-License-Identifier: Apache-2.0
import importlib.util
import json
from pathlib import Path
import sys
import subprocess
import tempfile
import time
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('native_steps', Path(__file__).with_name('native_steps.py'))
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)


class NativeStepTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.result = self.root / 'result'
        self.logs = self.root / 'logs'
        self.result.mkdir()
        self.logs.mkdir()

    def run_step(self, stage, code, *, timeout=2, budget=None):
        return m.run_step(self.result, self.logs, stage, [sys.executable, '-c', code],
                          time.monotonic() + 10 if budget is None else budget,
                          cap_seconds=timeout)

    def row(self, stage):
        return json.loads((self.result / f'step-{stage}.json').read_text())

    def test_capture_is_bounded_and_private(self):
        code, output = self.run_step('01-english-container',
                                     "import sys; print('/private/synthetic/container'); print('raw private output', file=sys.stderr)")
        self.assertEqual((code, output), (0, b'/private/synthetic/container\n'))
        self.assertEqual(self.row('01-english-container')['state'], 'success')
        self.assertNotIn('/private/', (self.result / 'step-01-english-container.json').read_text())
        self.assertIn('raw private output', (self.logs / '01-english-container.stderr').read_text())
        self.assertEqual(set(p.name for p in self.result.iterdir()), {'step-01-english-container.json'})
        code, output = self.run_step('02-english-container', "print('x' * 4097)")
        self.assertEqual((code, output), (1, b''))
        self.assertEqual(self.row('02-english-container')['state'], 'invalid_capture')

    def test_failure_and_budget_exhaustion_cannot_launch_or_pass(self):
        code, output = self.run_step('01-english-install', 'raise SystemExit(9)')
        self.assertEqual((code, output), (9, b''))
        self.assertEqual(self.row('01-english-install')['state'], 'nonzero_exit')
        marker = self.root / 'unexpected'
        code, _ = self.run_step('02-english-install', f"open({str(marker)!r},'w').close()",
                                budget=time.monotonic() - 1)
        self.assertEqual(code, 124)
        self.assertFalse(marker.exists())
        self.assertEqual(self.row('02-english-install')['state'], 'budget_exhausted')
        # Cleanup remains bounded and available after the global run budget.
        code, _ = self.run_step('simulator-delete', 'pass', budget=time.monotonic() - 1)
        self.assertEqual(code, 0)
        self.assertEqual(self.row('simulator-delete')['state'], 'success')

    def test_timeout_kills_only_owned_process_group_and_retains_step(self):
        marker = self.root / 'descendant-escaped'
        child = f"import signal,time; signal.signal(signal.SIGTERM, signal.SIG_IGN); time.sleep(1); open({str(marker)!r},'w').close()"
        parent = ("import subprocess,sys,time; "
                  f"subprocess.Popen([sys.executable,'-c',{child!r}]); time.sleep(60)")
        with patch.object(m, 'TERMINATION_GRACE_SECONDS', 0.05):
            started = time.monotonic()
            code, output = self.run_step('01-english-drive', parent, timeout=0.25)
            self.assertLess(time.monotonic() - started, 2)
        self.assertEqual((code, output), (124, b''))
        row = self.row('01-english-drive')
        self.assertEqual(row['state'], 'timed_out')
        self.assertEqual(row['timeout_ms'], 250)
        self.assertEqual(row['returncode'], 124)
        time.sleep(1.1)
        self.assertFalse(marker.exists())

    def test_actual_cli_relay_of_captured_output_and_stdin(self):
        command = [sys.executable, str(Path(__file__).with_name('native_steps.py')),
                   '--result', str(self.result), '--logs', str(self.logs),
                   '--budget-end', str(time.monotonic()+10), '01-english-container',
                   sys.executable, '-c', 'import sys; print(sys.stdin.read().strip())']
        done = subprocess.run(command, input=b'/synthetic/container\n', capture_output=True, timeout=5)
        self.assertEqual(done.returncode, 0)
        self.assertEqual(done.stdout, b'/synthetic/container\n')
        self.assertIn(b'[01-english-container] start', done.stderr)
        self.assertIn(b'[01-english-container] success', done.stderr)
        self.assertEqual(self.row('01-english-container')['state'], 'success')

    def test_logs_must_not_enter_artifact(self):
        nested = self.result / 'raw'
        nested.mkdir()
        with self.assertRaisesRegex(ValueError, 'Raw command logs'):
            m.run_step(self.result, nested, 'simulator-boot', [sys.executable, '-c', 'pass'],
                       time.monotonic() + 10)
        self.assertEqual(set(p.name for p in self.result.iterdir()), {'raw'})

    def test_missing_or_interrupted_progress_cannot_qualify(self):
        with self.assertRaisesRegex(ValueError, 'Missing bounded'):
            m.proved_steps(self.result)
        for label, seconds in m.STAGE_SECONDS.items():
            if label in m.RECOVERY_SECONDS:
                continue
            data = dict(m.SAFE_FIELDS, step=label, state='success', returncode=0,
                        timeout_ms=seconds * 1000, elapsed_ms=12)
            (self.result / f'step-{label}.json').write_text(json.dumps(data))
        for trial in m.TRIALS:
            (self.result / f'driver-{trial}.json').write_text(
                json.dumps(dict(m.SAFE_FIELDS, trial=trial, state='receipt_written')))
        count = len(m.STAGE_SECONDS) - len(m.RECOVERY_SECONDS) + len(m.TRIALS)
        self.assertEqual(len(m.proved_steps(self.result)), count)
        path = self.result / 'step-02-english-drive.json'
        original = self.row('02-english-drive')
        for state in ('started', 'timed_out', 'nonzero_exit', 'interrupted'):
            path.write_text(json.dumps(dict(original, state=state)))
            with self.subTest(state=state), self.assertRaisesRegex(ValueError, 'command incomplete'):
                m.proved_steps(self.result)
        path.write_text(json.dumps(original))
        (self.result / 'driver-02-english.json').write_text(
            json.dumps(dict(m.SAFE_FIELDS, trial='02-english', state='driver_entered')))
        with self.assertRaisesRegex(ValueError, 'driver response incomplete'):
            m.proved_steps(self.result)


if __name__ == '__main__':
    unittest.main()
