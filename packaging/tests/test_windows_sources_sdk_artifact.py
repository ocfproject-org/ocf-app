# SPDX-License-Identifier: Apache-2.0
"""Synthetic cross-host SDK archive contract, not a native or publishing proof."""
import hashlib
import json
import os
from pathlib import Path
import runpy
import stat
import subprocess
import tempfile
import unittest
from zipfile import ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[2]
M = runpy.run_path(str(ROOT / 'packaging/windows-sources-sdk-artifact.py'))
SOURCE = subprocess.check_output(['git', '-C', str(ROOT), 'rev-parse', 'HEAD'], text=True).strip()


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


class WindowsSourcesArtifact(unittest.TestCase):
    def fixture(self, d, *, mutate=None):
        dll = b'synthetic bridge bytes'
        notices = {'mega-sdk-license.txt': b'synthetic SDK license', 'vcpkg/icu.txt': b'synthetic dependency'}
        receipt = {'schema': 1, 'provider': 'mega', 'app_source': SOURCE,
                   'source_files': {f.relative_to(ROOT).as_posix(): digest(f.read_bytes()) for f in
                                    sorted((ROOT / 'native/audio_sources').iterdir())
                                    if f.is_file() and f.suffix in ('.h', '.cpp', '.txt')},
                   **M['STAGE']['PINS'], 'target': 'windows-x64', 'library': M['DLL'],
                   'sha256': digest(dll), 'notices': {k: digest(v) for k, v in notices.items()}}
        files = {M['DLL']: dll, M['RECEIPT']: json.dumps(receipt).encode(),
                 **{'notices/' + k: v for k, v in notices.items()}}
        if mutate:
            mutate(files)
        archive = d / 'artifact.zip'
        with ZipFile(archive, 'w') as z:
            for name, data in files.items():
                z.writestr(name, data)
        args = {'artifact_id': '123', 'artifact_digest': digest(archive.read_bytes()),
                'source': SOURCE, 'run': '456', 'attempt': '2'}
        metadata = {'id': 123, 'digest': 'sha256:' + args['artifact_digest'], 'expired': False,
                    'name': f'ocf-windows-sources-bridge-{SOURCE}-456-2',
                    'size_in_bytes': archive.stat().st_size,
                    'workflow_run': {'id': 456, 'head_sha': SOURCE}}
        return archive, metadata, d / 'build-work/bridge', args

    def test_exact_bound_artifact_then_existing_native_receipt_verifier(self):
        with tempfile.TemporaryDirectory() as t:
            archive, metadata, output, args = self.fixture(Path(t))
            receipt = M['extract'](archive, metadata, output, **args)
            self.assertEqual(receipt['app_source'], SOURCE)
            self.assertEqual(digest((output / M['DLL']).read_bytes()), receipt['sha256'])
            self.assertRaises(ValueError, M['extract'], archive, metadata, output, **args)

    def test_reject_another_run_attempt_source_id_digest_or_expired_record(self):
        for bad in ({'id': 124}, {'expired': True}, {'name': 'wrong'}, {'digest': 'sha256:' + 'a' * 64},
                    {'size_in_bytes': 1}, {'workflow_run': {'id': 999, 'head_sha': SOURCE}},
                    {'workflow_run': {'id': 456, 'head_sha': 'a' * 40}}):
            with self.subTest(bad=bad), tempfile.TemporaryDirectory() as t:
                archive, metadata, output, args = self.fixture(Path(t))
                self.assertRaises(ValueError, M['extract'], archive, {**metadata, **bad}, output, **args)
                self.assertFalse(output.exists())

    def test_reject_rehashed_zip_with_unexpected_or_modified_bridge(self):
        for name, data in (('../escape', b'bad'), ('notices/../../escape.txt', b'bad'),
                           ('OCF_DESKTOP_AUDIO_SOURCES.DLL', b'bad'), ('notices/vcpkg/NUL.txt', b'bad'),
                           (M['DLL'], b'modified'),
                           ('notices/vcpkg/icu.txt', b'modified'), ('notices/vcpkg/extra.txt', b'extra')):
            with self.subTest(name=name), tempfile.TemporaryDirectory() as t:
                archive, metadata, output, args = self.fixture(Path(t), mutate=lambda f: f.update({name: data}))
                self.assertRaises(ValueError, M['extract'], archive, metadata, output, **args)
                self.assertFalse((Path(t) / 'escape').exists())

    def test_reject_duplicate_and_symlink_entries_before_extraction(self):
        for symlink in (False, True):
            with self.subTest(symlink=symlink), tempfile.TemporaryDirectory() as t:
                archive, metadata, output, args = self.fixture(Path(t))
                with ZipFile(archive, 'a') as z:
                    if symlink:
                        info = ZipInfo('notices/vcpkg/link.txt')
                        info.create_system = 3
                        info.external_attr = stat.S_IFLNK << 16
                        z.writestr(info, 'x')
                    else:
                        # Case-insensitive Windows paths must never alias.
                        z.writestr('notices/vcpkg/ICU.txt', 'duplicate')
                args['artifact_digest'] = digest(archive.read_bytes())
                metadata['digest'] = 'sha256:' + args['artifact_digest']
                metadata['size_in_bytes'] = archive.stat().st_size
                self.assertRaises(ValueError, M['extract'], archive, metadata, output, **args)
                self.assertFalse(output.exists())

    def test_actual_workflow_uses_2022_for_build_and_2025_for_runtime_only(self):
        workflow = (ROOT / '.github/workflows/app-release-candidates.yml').read_text()
        sdk = workflow.split('  windows-sources-sdk:\n', 1)[1].split('  windows:\n', 1)[0]
        package = workflow.split('  windows:\n', 1)[1].split('  android:\n', 1)[0]
        self.assertIn('runs-on: windows-2022', sdk)
        self.assertIn('github.ref_protected', sdk)
        self.assertIn("needs.freeze-plan.result == 'success'", sdk)
        self.assertIn("ordinary-desktop-sources.py prepare", sdk)
        self.assertNotIn("ordinary-desktop-sources.py prepare", package)
        self.assertIn('runs-on: windows-2025', package)
        self.assertIn('actions: read', package)
        self.assertIn('test "$SDK_RESULT" = success', package)
        self.assertIn('needs.windows-sources-sdk.outputs.artifact-id', package)
        self.assertIn('needs.windows-sources-sdk.outputs.artifact-digest', package)
        proof = package.index('windows-sources-sdk-artifact.py')
        for check in ('isolated-windows-native-sources-proof.py',
                      'stage-desktop-sources.py --prepared', 'windows-guided-held-package-ui.ps1',
                      'windows-installed-sources-test.ps1', 'ordinary-desktop-sources.py record'):
            self.assertGreater(package.index(check), proof)
        helper = (ROOT / 'packaging/isolated-windows-native-sources-proof.py').read_text()
        self.assertIn('keyboard_preflight_scope', helper)
        self.assertIn('windows-native-keyboard-preflight.ps1', helper)
        self.assertIn('desktop-source-native-test.py', helper)
        self.assertIn('subprocess.run(keyboard, cwd=work, check=True)', helper)
        self.assertIn('subprocess.run(native, cwd=work,', helper)
        self.assertIn('require_clean(repo, source, "before native qualification")', helper)
        self.assertIn('require_clean(repo, source, "after native qualification")', helper)
        setup = workflow.split('  windows-setup:\n', 1)[1]
        self.assertIn('runs-on: windows-2025', setup)


    def test_all_ordinary_windows_jobs_apply_known_byte_mode_before_checkout(self):
        workflow = (ROOT / '.github/workflows/app-release-candidates.yml').read_text()
        held = (ROOT / '.github/workflows/guided-desktop-native-proof.yml').read_text()
        settings = ("GIT_CONFIG_COUNT: '2'", "GIT_CONFIG_KEY_0: core.autocrlf",
                    "GIT_CONFIG_VALUE_0: 'false'", "GIT_CONFIG_KEY_1: core.eol",
                    "GIT_CONFIG_VALUE_1: lf")
        for first, following in (('windows-sources-sdk', 'windows'), ('windows', 'android'),
                                 ('windows-setup', 'publish-desktop')):
            block=workflow.split(f'  {first}:\n',1)[1].split(f'  {following}:\n',1)[0]
            for setting in settings:
                self.assertIn(setting,held)
                self.assertLess(block.index(setting), block.index('actions/checkout@'))
            self.assertIn('git status --porcelain --untracked-files=all',block)
            self.assertLess(block.index('Verify initial byte-preserving Windows checkout'),
                            block.index('git checkout-index --all --force'))

    def test_initial_git_environment_overrides_windows_conversion_and_still_detects_real_edits(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo=Path(tmp)/'source'; repo.mkdir()
            def git(*args, env=None):
                return subprocess.check_output(['git','-C',str(repo),*args],env=env,stderr=subprocess.STDOUT)
            base=dict(os.environ)
            for k in tuple(base):
                if k.startswith('GIT_CONFIG_'): base.pop(k)
            env={**base,'GIT_CONFIG_COUNT':'2','GIT_CONFIG_KEY_0':'core.autocrlf',
                 'GIT_CONFIG_VALUE_0':'false','GIT_CONFIG_KEY_1':'core.eol','GIT_CONFIG_VALUE_1':'lf'}
            git('init','-q',env=base);git('config','user.name','Synthetic conversion fixture',env=base)
            git('config','user.email','test@example.invalid',env=base)
            git('config','core.autocrlf','false',env=base)
            files={'lf.txt':b'one\ntwo\n','crlf.txt':b'one\r\ntwo\r\n',
                   'mixed.txt':b'one\r\ntwo\n'}
            for path,data in files.items():(repo/path).write_bytes(data)
            git('add','.',env=base);git('commit','-qm','fixture',env=base)
            git('config','core.autocrlf','true',env=base)
            for path in files:(repo/path).unlink()
            git('checkout-index','--all','--force',env=env)
            self.assertEqual(git('config','--get','core.autocrlf',env=env).strip(),b'false')
            self.assertEqual({path:(repo/path).read_bytes() for path in files},files)
            self.assertEqual(git('status','--porcelain','--untracked-files=all',env=env),b'')
            (repo/'lf.txt').write_bytes(b'actual modification\n')
            self.assertIn(b'lf.txt',git('status','--porcelain','--untracked-files=all',env=env))


if __name__ == '__main__':
    unittest.main()
