# SPDX-License-Identifier: Apache-2.0
"""Portable synthetic diagnostic fixtures, never evidence of Apple SDK builds."""
import importlib.util
import json
from pathlib import Path
import shlex
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[3]
APPLE = ROOT / 'packaging/apple'
SPEC = importlib.util.spec_from_file_location('diag', APPLE / 'tvos-compiler-diagnostics.py')
D = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(D)


class CompilerDiagnosticTests(unittest.TestCase):
    def test_early_error_not_lost_and_warning_cap(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d) / 'checkout'; evidence = Path(d) / 'evidence'; evidence.mkdir()
            log = evidence / 'xcode-build-appletvos.txt'
            loc = root / 'tvos/product/OCFTVProduct.swift'
            log.write_text(f'{loc}:128:57: error: cannot convert value of type Foo to Bar\n' +
                           ''.join(f'warning: fixture warning {i}\n' for i in range(150)) +
                           'SwiftCompile normal arm64 [arbitrary compiler command]\n' * 500 +
                           '** BUILD FAILED **\n')
            r = D.collect(root, evidence, 65)
            self.assertEqual(r['build_exit'], 65)
            self.assertEqual(r['observed'], {'error': 1, 'warning': 150})
            self.assertEqual(r['diagnostics'][0], {'file':'tvos/product/OCFTVProduct.swift','line':128,'column':57,
                'log':'xcode-build-appletvos.txt','severity':'error','message':'cannot convert value of type Foo to Bar'})
            self.assertEqual(len(r['diagnostics']), 25)
            self.assertNotIn('arbitrary compiler command',json.dumps(r))
            self.assertNotIn(str(root),json.dumps(r))

    def test_redaction_and_no_arbitrary_content(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d)/'checkout'; evidence=Path(d)/'evidence'; evidence.mkdir()
            log=evidence/'xcode-build-appletvos.txt'
            log.write_text('SwiftCompile raw arbitrary credentials ghp_this_is_not_real_123456\n'
                           '  source excerpt: Private Person\n'
                           '/Users/Private Person/private.swift:7:9: error: cannot locate /Users/Private Person/file.swift\n'
                           'error: Authorization: Bearer fictitious_token_123456\n'
                           'warning: invalid input https://secret.invalid/data?token=private\n'
                           'warning: invalid file "/Users/Private Person/secret.swift"\n'
                           'command a.swift:1:2: error: do not retain fake command line\n'
                           + 'x'*(D.LINE_LIMIT+10)+'error: oversized continuation\n'
                           + 'warning: '+ 'w'*1000+'\n')
            (evidence/'unreviewed.txt').write_text('error: arbitrary other file\n')
            (evidence/'native-appletvos.txt').symlink_to(evidence/'unreviewed.txt')
            r=D.collect(root,evidence,65); out=json.dumps(r)
            self.assertEqual(r['observed'],{'error':2,'warning':3})
            self.assertEqual(r['diagnostics'][0]['file'],'<external-source>')
            self.assertEqual(r['diagnostics'][0]['message'],'cannot locate <redacted-path-and-following-text>')
            self.assertIn('<redacted sensitive diagnostic>',out)
            self.assertIn('<redacted-path>',out)
            for secret in ('Private Person','fictitious_token','secret.invalid','ghp_this','arbitrary','fake command','oversized continuation','unreviewed.txt'):
                self.assertNotIn(secret,out)
            self.assertEqual(len(r['diagnostics'][-1]['message']),D.MESSAGE_LIMIT)

    def test_no_diagnostic_does_not_invent_error(self):
        with tempfile.TemporaryDirectory() as d:
            evidence=Path(d); (evidence/'xcode-build-appletvos.txt').write_text('SwiftCompile normal arm64\n** BUILD FAILED **\n')
            r=D.collect(ROOT,evidence,65)
            self.assertEqual(r['observed'],{'error':0,'warning':0});self.assertEqual(r['diagnostics'],[])
            self.assertEqual(r['build_exit'],65)

    def test_real_shell_trap_preserves_exit_65_and_retains_early_error(self):
        # Execute only the production failure-handler shell block against an
        # owned synthetic log/exit, never a substituted SDK or build command.
        script=(APPLE/'tvos-product-rehearsal.sh').read_text()
        trap=script[script.index('report_failure() {'):script.index('xcodebuild -version')]
        with tempfile.TemporaryDirectory() as d:
            evidence=Path(d); log=evidence/'xcode-build-appletvos.txt'
            log.write_text(f'{ROOT}/tvos/product/OCFTVProduct.swift:9:11: error: synthetic early type failure\n'+'raw log\n'*150)
            cmd=f'set -euo pipefail\nroot={shlex.quote(str(ROOT))}\nevidence={shlex.quote(str(evidence))}\n'+trap+"\nbash -c 'exit 65'\n"
            p=subprocess.run(['bash','-c',cmd],capture_output=True,text=True)
            self.assertEqual(p.returncode,65,p.stderr)
            self.assertNotIn('raw log',p.stdout)
            r=json.loads((evidence/'compiler-diagnostics.json').read_text())
            self.assertEqual(r['build_exit'],65)
            self.assertEqual(r['diagnostics'][0]['message'],'synthetic early type failure')

    def test_nested_wrapper_retains_only_bounded_receipt_and_terminal_status(self):
        script=(APPLE/'tvos-recording-cache-rehearsal.sh').read_text()
        nested=script[script.index('# Keep raw nested stdout'):script.index('for sdk in appletvos appletvsimulator')]
        with tempfile.TemporaryDirectory() as d:
            root=Path(d)/'fixture'; out=Path(d)/'work'; evidence=out/'evidence'; evidence.mkdir(parents=True)
            fixture=root/'packaging/apple/tvos-product-rehearsal.sh'; fixture.parent.mkdir(parents=True)
            fixture.write_text('mkdir -p "$1/evidence"\nprintf \'{"schema":1,"build_exit":65}\\n\' > "$1/evidence/compiler-diagnostics.json"\necho "arbitrary private raw log"\nexit 65\n')
            cmd='set -euo pipefail\n'+f'root={shlex.quote(str(root))}\nout={shlex.quote(str(out))}\nevidence={shlex.quote(str(evidence))}\n'+nested
            p=subprocess.run(['bash','-c',cmd],capture_output=True,text=True)
            self.assertEqual(p.returncode,65,p.stderr)
            self.assertIn('arbitrary private raw log',(out/'prior-product.log').read_text())
            self.assertEqual({x.name for x in evidence.iterdir()},{'prior-product.txt','prior-product-diagnostics.json'})
            self.assertNotIn('arbitrary', (evidence/'prior-product.txt').read_text())
            self.assertEqual(json.loads((evidence/'prior-product-diagnostics.json').read_text())['build_exit'],65)
            # A nominal success still requires the original real gate marker.
            for emitted, expected in (('OCF_TVOS_PRODUCT_REHEARSAL_PASS',0),('not a proof marker',1)):
                fixture.write_text("printf '%s\\n' "+shlex.quote(emitted)+"\nexit 0\n")
                p=subprocess.run(['bash','-c',cmd],capture_output=True,text=True)
                self.assertEqual(p.returncode,expected,p.stderr)


if __name__=='__main__':unittest.main()
