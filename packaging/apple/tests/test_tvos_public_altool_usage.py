import contextlib
import importlib.util
import io
from pathlib import Path
import subprocess
from types import SimpleNamespace
import unittest

ROOT=Path(__file__).resolve().parents[3]
D=ROOT/'packaging/apple/tvos-release-draft'
spec=importlib.util.spec_from_file_location('usage',D/'altool-public-usage.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
class PublicUsage(unittest.TestCase):
    def test_full_public_usage_informational_even_when_parser_unknown(self):
        seen=[]
        def run(cmd,**kw):
            seen.append(cmd)
            self.assertEqual(set(kw['env']),{'PATH','HOME','TMPDIR','DEVELOPER_DIR','LANG','LC_ALL','TERM','MANPAGER','PAGER'})
            self.assertEqual(kw['stdin'],subprocess.DEVNULL)
            self.assertNotIn('--apiKey',cmd)
            self.assertNotIn('-f',cmd)
            if '--validate-app' in cmd:return SimpleNamespace(stdout=b'Usage: validate-app --file INPUT; platform inferred from file\n',returncode=0)
            if '--upload-app' in cmd:return SimpleNamespace(stdout=b'Usage: upload-app --file INPUT\n',returncode=64)
            return SimpleNamespace(stdout=b'public usage\n',returncode=0)
        out=io.StringIO()
        with contextlib.redirect_stdout(out):records,w=m.capture(run=run)
        self.assertIn('platform inferred from file',out.getvalue())
        self.assertIn('Usage: upload-app --file INPUT',out.getvalue())
        self.assertIsNone(w['platform'])
        self.assertEqual(records['upload-help']['exit_code'],64)
        self.assertEqual(len(seen),7)
        self.assertIn('informational_private_proof_no_provider_operation',out.getvalue())

    def test_actual_literal_parser_advisory_and_bounded_unknown(self):
        def run(cmd,**kw):
            if '--validate-app' in cmd:return SimpleNamespace(stdout=b'--type {ios | macos | appletvos}',returncode=0)
            if '--upload-app' in cmd:raise subprocess.TimeoutExpired(cmd,20,output=b'partial public usage')
            return SimpleNamespace(stdout=b'public usage',returncode=0)
        with contextlib.redirect_stdout(io.StringIO()):r,w=m.capture(run=run)
        self.assertEqual(w['platform'],'appletvos')
        self.assertTrue(r['upload-help']['timed_out'])
        self.assertIsNone(r['upload-help']['exit_code'])

    def test_private_proof_workflow_no_provider_and_no_parser_gate(self):
        # Exact immutable successful private proof, not the later upload
        # activation's intentionally different current workflow.
        text=subprocess.check_output(['git','-C',str(ROOT),'show',
            '9fe950f38b6678f9e2485a61020bd9cbfc919a3f:.github/workflows/apple-tvos-store-autonomous.yml']).decode()
        self.assertIn('OCF_TVOS_MODE: proof',text)
        self.assertIn('altool-public-usage.py',text)
        self.assertNotIn('signing.sh upload',text)
        self.assertNotIn('secrets.APPLE_UPLOAD_',text)
        self.assertNotIn('admission.py reserve',text)
        self.assertLess(text.index('altool-public-usage.py'),text.index('secrets.APPLE_DISTRIBUTION_P12_BASE64'))
