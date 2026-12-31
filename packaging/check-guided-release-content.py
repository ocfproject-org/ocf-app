#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Held, read-only guided installer content check; never admits publication.

Android APK/AAB, DEB, app ZIP and IPA are inspected directly; Windows Setup,
macOS PKG/DMG or installed apps use trees from an independent native installer
verifier. Package identity, extraction binding where needed, native capability
and runtime/upgrade proof remain required.
No flag can convert this content check into a release or native proof.
"""
from argparse import ArgumentParser
from hashlib import sha256
from importlib import import_module
import json
from pathlib import Path
import re
import stat
import subprocess
import tarfile
from zipfile import ZipFile, BadZipFile

ROOT = Path(__file__).resolve().parents[1]
android = import_module('check-guided-android-assets')
apple = import_module('prepare-apple-guided-visual')
locale = import_module('regular-locale-payload')
notes = import_module('stage-localized-release-notes')
ANDROID = {'github-preview': 'apk', 'play': 'aab'}
UNSUPPORTED = {
    'fdroid': 'F-Droid lacks an independently admitted guided/native/locale package contract; never substitute Play.',
    'tvos': 'tvOS requires the full independent native guided product and its own localized content/archive contract; never substitute iOS.',
}
# The exact built-in content, not a copied user media library or a newly
# downloaded recording. Verify the supplied repository bytes only.
COMMON = (
    'assets/catalog/catalog.json', 'assets/personal/official-0.3.0.json',
    'assets/focus/official-beds.json', 'assets/focus/farfield-presets.json',
    'assets/focus/focus-up.flac', 'assets/focus/focus-down.flac',
    'assets/ambience/rain.flac', 'assets/ambience/ocean-surf.flac',
    'assets/ambience/rain-field-v1.flac', 'assets/ambience/ocean-field-v1.flac',
    'assets/ambience/sea-field-v1.flac', 'assets/ambience/FIELD_RECORDINGS.md',
    'assets/help/journey-narration.json',
    'assets/help/listening-help.json', 'assets/help/listening-help-es.json',
    'assets/help/listening-help-pt-BR.json', 'assets/help/listening-help-fr.json',
    'assets/help/listening-help-zh-Hans.json',
)
MAX_MEMBER = 12 << 20
HEX40 = re.compile(r'[0-9a-f]{40}\Z')
HEX64 = re.compile(r'[0-9a-f]{64}\Z')


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest_file(path):
    h = sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()


def source_checkout(source):
    require(isinstance(source, str) and HEX40.fullmatch(source), 'Use the exact selected product-source SHA')
    git = ['git', '--no-replace-objects', '-C', str(ROOT)]
    require(subprocess.check_output([*git, 'rev-parse', 'HEAD'], text=True).strip() == source,
            'Content verifier must run from the exact reviewed product-source checkout')
    require(not subprocess.check_output([*git, 'status', '--porcelain', '--untracked-files=no']),
            'Tracked source differs from exact product commit')


def art_assets(root):
    return {'assets/labs/' + name: locale.read_regular(root, 'assets/labs/' + name, MAX_MEMBER)
            for name in android.ART}


def common_assets(root):
    return {name: locale.read_regular(root, name, MAX_MEMBER) for name in COMMON}


def native_assets(root, channel):
    # Apple helper binds each exact public runtime to its native Swift hash and
    # the reviewed immutable integration/license receipts. That is a source
    # content check, not evidence that the compiled mark is true.
    expected = apple.expected(root)
    if channel in locale.APPLE_CHANNELS:
        return expected
    require(channel in locale.DESKTOP_CHANNELS, 'Unsupported native runtime channel')
    rename = {'stillwater': 'stillwater.html', 'stillwater-light-box': 'light-box.html',
              'stillwater-paths': 'paths.html'}
    out = {}
    for name, raw in expected.items():
        scene, tail = name.split('/', 1)
        out[rename[scene] if tail == 'index.html' else 'notices/' + name] = raw
    out['protocol.js'] = locale.read_regular(root, 'native/guided_desktop/protocol.js', MAX_MEMBER)
    return out


def exact_tree(root, expected):
    require(root.is_dir() and not root.is_symlink(), 'Missing or redirected content root')
    actual = set()
    for path in root.rglob('*'):
        require(not path.is_symlink() and (path.is_dir() or path.is_file()), 'Unsafe runtime tree member')
        if path.is_file():
            actual.add(path.relative_to(root).as_posix())
    require(actual == set(expected), f'Unexpected or missing exact runtime files: {actual ^ set(expected)}')
    for path, raw in expected.items():
        require(locale.read_regular(root, path, MAX_MEMBER) == raw, 'Runtime bytes differ: ' + path)
    return len(expected)


def check_tree(root, flutter, native, channel, expected_locale, frozen, expected_notes):
    require(channel in locale.DESKTOP_CHANNELS | locale.APPLE_CHANNELS, 'Unexpected extracted-tree channel')
    art = art_assets(root)
    exact_tree(flutter / 'assets/labs', {name.removeprefix('assets/labs/'): raw for name, raw in art.items()})
    expected = native_assets(root, channel)
    if channel in locale.APPLE_CHANNELS:
        require(native is None, 'Apple detailed assets must be inside actual Flutter assets')
        for path in (flutter / 'assets', flutter / 'assets/guided-apple'):
            require(not path.is_symlink(), 'Redirected Apple guided runtime directory')
        count = exact_tree(flutter / 'assets/guided-apple', expected)
    else:
        require(native is not None and native.name == 'ocf_guided' and native.parent == flutter.parent,
                'Desktop runtime must be the actual sibling data/ocf_guided directory')
        require(not flutter.parent.is_symlink(), 'Redirected desktop data root')
        count = exact_tree(native, expected)
    locale.verify_native_tree(flutter, expected_locale, {channel})
    for path, raw in {**common_assets(root), **expected_notes, 'CHANGELOG.md': frozen}.items():
        require(locale.read_regular(flutter, path, MAX_MEMBER) == raw, 'Bundled exact content differs: ' + path)
    return {'runtime_files': count, 'art_files': len(art), 'common_content_files': len(COMMON),
            'content_scope': 'extracted-content-tree-only', 'archive_to_tree_binding_verified': False}


def check_android(root, package, channel, expected_locale, frozen, expected_notes):
    kind = ANDROID[channel]
    require(package.is_file() and not package.is_symlink(), 'Expected actual Android package file')
    prefix = 'base/assets/flutter_assets/' if kind == 'aab' else 'assets/flutter_assets/'
    expected_guided = android.expected_assets(root)
    with ZipFile(package) as archive:
        # The existing locale gate also rejects duplicate/noncanonical ZIP
        # members and verifies the closed locale set + unchanged English.
        locale.verify_archive(archive, kind, expected_locale)
        rows = {entry.filename: entry for entry in archive.infolist()}
        asset_prefix = 'base/assets/' if kind == 'aab' else 'assets/'
        for path, raw in expected_guided.items():
            require(locale.archive_file(archive, rows, asset_prefix + path, MAX_MEMBER) == raw,
                    'Bounded guided runtime or art bytes differ: ' + path)
        for path, raw in {**common_assets(root), **expected_notes, 'CHANGELOG.md': frozen}.items():
            require(locale.archive_file(archive, rows, prefix + path, MAX_MEMBER) == raw,
                    'Bundled exact content differs: ' + path)
    count = android.verify(root, package, kind, True)
    return {'runtime_files': count - len(android.ART), 'art_files': len(android.ART),
            'common_content_files': len(COMMON), 'content_scope': 'actual-android-package-asset-bytes',
            'package_sha256': digest_file(package)}



def clean_member(name):
    # dpkg's data tar conventionally prefixes relative entries with ./.
    value = name.removeprefix('./').removesuffix('/')
    require(value and not value.startswith('/') and '\\' not in value and
            all(part not in ('', '.', '..') for part in value.split('/')),
            'Noncanonical package member: ' + name)
    return value


def archive_prefix(channel, names):
    if channel == 'github-linux-deb':
        return 'usr/lib/ocf-preview/data/flutter_assets/'
    if channel == 'github-windows-preview':
        pattern = r'(?:[^/]+/)?data/flutter_assets/CHANGELOG\.md'
    elif channel.startswith('apple-ios-'):
        pattern = r'Payload/[^/]+\.app/Frameworks/App\.framework/flutter_assets/CHANGELOG\.md'
    elif channel.startswith('apple-macos-'):
        pattern = r'[^/]+\.app/Contents/Frameworks/App\.framework/Resources/flutter_assets/CHANGELOG\.md'
    else:
        raise ValueError('Unsupported native archive channel')
    candidates = [name.removesuffix('CHANGELOG.md') for name in names if re.fullmatch(pattern, name)]
    require(len(candidates) == 1, 'Expected exactly one canonical app Flutter asset root')
    return candidates[0]


def verify_native_members(root, channel, prefix, members, expected_locale, frozen, expected_notes):
    """Inspect regular members only. No archive extraction or execution."""
    guided = native_assets(root, channel)
    native_prefix = (prefix + 'assets/guided-apple/' if channel in locale.APPLE_CHANNELS else
                     prefix.removesuffix('flutter_assets/') + 'ocf_guided/')
    expected = {prefix + name: sha256(raw).hexdigest() for name, raw in
                {**art_assets(root), **common_assets(root), **expected_notes, 'CHANGELOG.md': frozen}.items()}
    expected.update({prefix + name: digest for name, digest in
                     {**expected_locale['english'], **expected_locale['localized']}.items()})
    expected[prefix + locale.RECEIPT] = locale.sha(locale.encode(expected_locale))
    expected.update({native_prefix + name: sha256(raw).hexdigest() for name, raw in guided.items()})
    seen = set(); verified = set()
    for name, directory, regular, size, reader in members:
        if name in ('', '.', './') and directory:
            continue
        key = clean_member(name)
        require(key not in seen, 'Duplicate native archive member: ' + key)
        seen.add(key)
        relative = key.removeprefix(prefix) if key.startswith(prefix) else ''
        protected = (key.startswith(native_prefix) or key == native_prefix.rstrip('/') or
                     relative.startswith('assets/labs/') or relative == 'assets/labs' or
                     locale.LOCALE_MEMBER.fullmatch(relative))
        if protected:
            require(any(path.startswith(key + '/') for path in expected) if directory else key in expected,
                    'Unexpected guided or locale member: ' + key)
        if key in expected:
            require(regular and 0 < size <= MAX_MEMBER, 'Missing, oversized or unsafe native archive member: ' + key)
            raw = reader(MAX_MEMBER + 1)
            require(len(raw) == size and sha256(raw).hexdigest() == expected[key],
                    'Exact native archive bytes differ: ' + key)
            verified.add(key)
    require(verified == set(expected), 'Missing exact native archive members: ' + str(set(expected) - verified))
    return len(guided)


def check_native_archive(root, package, channel, expected_locale, frozen, expected_notes):
    require(package.is_file() and not package.is_symlink(), 'Expected actual native archive file')
    if channel == 'github-linux-deb':
        require(package.suffix == '.deb', 'Linux content requires the actual DEB')
        prefix = archive_prefix(channel, ())
        with subprocess.Popen(['dpkg-deb', '--fsys-tarfile', str(package.resolve())], stdout=subprocess.PIPE) as proc:
            try:
                with tarfile.open(fileobj=proc.stdout, mode='r|*') as archive:
                    def rows():
                        for item in archive:
                            def read(limit):
                                with archive.extractfile(item) as handle:
                                    return handle.read(limit)
                            yield item.name, item.isdir(), item.isfile(), item.size, read
                    count = verify_native_members(root, channel, prefix, rows(), expected_locale, frozen, expected_notes)
            finally:
                # A rejected archive may still be generating tar data; closing
                # the pipe avoids blocking on an unread remainder.
                proc.stdout.close()
            require(proc.wait() == 0, 'Could not inspect DEB data archive')
    else:
        suffix = '.ipa' if channel.startswith('apple-ios-') else '.zip'
        require(package.suffix.lower() == suffix, f'Expected actual {suffix} app archive; Setup/PKG/DMG need verified native extraction')
        with ZipFile(package) as archive:
            names = [clean_member(item.filename) for item in archive.infolist()]
            prefix = archive_prefix(channel, names)
            def rows():
                for item in archive.infolist():
                    def read(limit):
                        with archive.open(item) as handle:
                            return handle.read(limit)
                    regular = not item.is_dir() and stat.S_IFMT(item.external_attr >> 16) in (0, stat.S_IFREG)
                    yield item.filename, item.is_dir(), regular, item.file_size, read
            count = verify_native_members(root, channel, prefix, rows(), expected_locale, frozen, expected_notes)
    return {'runtime_files': count, 'art_files': len(android.ART), 'common_content_files': len(COMMON),
            'content_scope': 'actual-native-archive-asset-bytes', 'package_sha256': digest_file(package)}

def check(root, source, channel, version, build, frozen, frozen_sha, *, package=None, flutter=None, native=None):
    if channel in UNSUPPORTED:
        raise ValueError(UNSUPPORTED[channel])
    require(channel in locale.PACKAGES, 'Unknown guided installer channel')
    expected_locale = locale.receipt(locale.load_pins(), channel, source, version, build)
    expected_notes = notes.expected_packs(root, frozen, version, frozen_sha)
    if channel in ANDROID:
        require(package is not None and flutter is None and native is None, 'Provide exactly the actual Android APK/AAB')
        result = check_android(root, package, channel, expected_locale, frozen, expected_notes)
    elif package is not None:
        require(flutter is None and native is None, 'Provide exactly the actual native app archive')
        result = check_native_archive(root, package, channel, expected_locale, frozen, expected_notes)
    else:
        require(flutter is not None and flutter.name == 'flutter_assets',
                'Provide actual app archive or extracted Flutter asset directory, not a source tree')
        result = check_tree(root, flutter, native, channel, expected_locale, frozen, expected_notes)
    return {**result, 'schema': 1, 'source': source, 'channel': channel, 'version': version, 'build': build,
            'locale_receipt_sha256': locale.sha(locale.encode(expected_locale)),
            'localized_files': len(expected_locale['localized']), 'unchanged_english_files': len(expected_locale['english']),
            'frozen_history_sha256': frozen_sha, 'localized_note_files': len(expected_notes),
            'exact_content_bytes_verified': True, 'native_identity_or_signer_verified': False,
            'native_feature_mark_verified': False, 'native_engine_exports_verified': False,
            'installed_runtime_verified': False, 'physical_qualification_verified': False,
            'release_admission_verified': False, 'publication_authorized': False}


def main():
    p = ArgumentParser(description=__doc__)
    p.add_argument('--source', required=True)
    p.add_argument('--channel', required=True, choices=tuple(locale.PACKAGES) + tuple(UNSUPPORTED))
    p.add_argument('--version', required=True)
    p.add_argument('--build', type=int, required=True)
    p.add_argument('--frozen-notes', type=Path, required=True)
    p.add_argument('--frozen-notes-sha256', required=True)
    p.add_argument('--package', type=Path)
    p.add_argument('--flutter-assets', type=Path)
    p.add_argument('--desktop-runtime', type=Path)
    a = p.parse_args()
    try:
        source_checkout(a.source)
        require(HEX64.fullmatch(a.frozen_notes_sha256) and a.frozen_notes.is_file() and not a.frozen_notes.is_symlink() and
                0 < a.frozen_notes.stat().st_size <= notes.LIMIT,
                'Expected independently frozen bounded notes and exact SHA-256')
        result = check(ROOT, a.source, a.channel, a.version, a.build, a.frozen_notes.read_bytes(),
                       a.frozen_notes_sha256, package=a.package, flutter=a.flutter_assets, native=a.desktop_runtime)
    except (ValueError, OSError, KeyError, BadZipFile, tarfile.TarError, subprocess.CalledProcessError) as e:
        p.error(str(e))
    print(json.dumps(result, sort_keys=True))


if __name__ == '__main__':
    main()
