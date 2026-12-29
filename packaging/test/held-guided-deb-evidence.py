#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Read-only held DEB inventory primitives for a future disposable runner.

No command line, install/upgrade operation, native route, production authority,
or package construction. Import only from a separately reviewed hosted
qualification driver. Tests use tiny synthetic filesystem/tar members; those
are not package or app evidence.
"""
import hashlib
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
import tarfile

BASELINE_VERSION = '0.1.0~alpha.900011-1'
GUIDED_VERSION = '0.1.0~alpha.900012-1'
PREFIX = 'usr/lib/ocf-preview/'
GUIDED_PREFIX = PREFIX + 'data/ocf_guided/'
STATIC = {
    'usr/bin/ocf-preview',
    'usr/share/applications/org.ocfproject.ocf.preview.desktop',
    'usr/share/applications/org.ocfproject.ocf.preview.safe-graphics.desktop',
    'usr/share/icons/hicolor/scalable/apps/org.ocfproject.ocf.preview.svg',
    'usr/share/doc/ocf-preview/copyright',
    'usr/share/doc/ocf-preview/linux-safe-graphics.md',
    'usr/share/doc/ocf-preview/LICENSE.miniaudio',
    'usr/share/doc/ocf-preview/LICENSE.libFLAC',
    'usr/share/doc/ocf-preview/BRANDING.md',
}
MAX_FILE = 512 << 20
MAX_BYTES = 2 << 30
MAX_MEMBERS = 40000
SHA = re.compile(r'[0-9a-f]{64}\Z')


def require(value):
    if not value:
        raise ValueError('held-deb-evidence-mismatch')


def digest_stream(stream, size):
    require(0 <= size <= MAX_FILE)
    h = hashlib.sha256()
    count = 0
    while block := stream.read(1 << 20):
        count += len(block)
        require(count <= size)
        h.update(block)
    require(count == size)
    return h.hexdigest()


def clean_name(raw):
    if raw.startswith('./'):
        raw = raw[2:]
    raw = raw.rstrip('/')
    if raw in ('', '.'):
        return ''
    p = PurePosixPath(raw)
    require(not p.is_absolute() and str(p) == raw and '..' not in p.parts
            and '\\' not in raw and not any(ord(c) < 32 for c in raw))
    require(raw == 'usr' or raw.startswith('usr/'))
    return raw


def payload_inventory(stream):
    """Read actual unextracted dpkg fsys tar stream; reject aliases and links.

    Current Flutter bundle layout is expected to contain ordinary files and
    dirs. Any real symlink/hardlink requires separate review, not silent
    acceptance or flattening by the witness.
    """
    files, dirs, seen = {}, set(), set()
    total = 0
    with tarfile.open(fileobj=stream, mode='r|') as archive:
        for member in archive:
            name = clean_name(member.name)
            require(name not in seen and len(seen) < MAX_MEMBERS
                    and member.uid == 0 and member.gid == 0)
            seen.add(name)
            if member.isdir():
                dirs.add(name)
                require(member.mode & 0o7000 == 0)
                continue
            require(name and member.isreg() and member.mode & 0o7000 == 0)
            require(name.startswith(PREFIX) or name in STATIC)
            total += member.size
            require(total <= MAX_BYTES)
            with archive.extractfile(member) as f:
                files[name] = (member.size, member.mode & 0o777, digest_stream(f, member.size))
    require('usr' in dirs and STATIC <= files.keys()
            and PREFIX + 'ocf_preview' in files
            and PREFIX + 'lib/libocf_engine.so' in files
            and files['usr/bin/ocf-preview'][1] & 0o111
            and files[PREFIX + 'ocf_preview'][1] & 0o111)
    require(not any(p in files for p in dirs))
    for name in files:
        require(all(str(p) in dirs for p in PurePosixPath(name).parents if str(p) != '.'))
    return files


def field(package, name):
    # Explicit single field; empty/duplicate fields fail the equality checks.
    value = subprocess.run(['dpkg-deb', '--field', str(package), name],
                           check=True, capture_output=True, timeout=10).stdout
    require(len(value) <= 4096)
    return value.decode('utf-8').strip()


def held_package(package, source, role):
    """Read metadata and actual payload; never extract or execute package."""
    require(role in ('baseline', 'guided') and re.fullmatch(r'[0-9a-f]{40}', source))
    package = Path(package)
    expected = BASELINE_VERSION if role == 'baseline' else GUIDED_VERSION
    require(package.name == f'ocf-held-guided-qualification-{role}.deb'
            and package.is_file() and not package.is_symlink()
            and 0 < package.stat().st_size <= MAX_FILE)
    for key, value in {
        'Package': 'ocf-preview', 'Version': expected, 'Architecture': 'amd64',
        'X-OCF-Held-Guided-Qualification': role,
        'X-OCF-Held-Guided-Source': source,
    }.items():
        require(field(package, key) == value)
    depends = field(package, 'Depends')
    for lib in ('libwebkit2gtk-4.1-0 (>= 2.40)', 'libjavascriptcoregtk-4.1-0 (>= 2.40)'):
        require((lib in depends.split(', ')) == (role == 'guided'))
    process = subprocess.Popen(['dpkg-deb', '--fsys-tarfile', str(package)],
                               stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    try:
        files = payload_inventory(process.stdout)
    finally:
        process.stdout.close()
        if process.poll() is None:
            try:
                process.wait(timeout=30)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()
    require(process.returncode == 0)
    require(any(k.startswith(GUIDED_PREFIX) for k in files) == (role == 'guided'))
    with package.open('rb') as f:
        sha = digest_stream(f, package.stat().st_size)
    return files, {'sha256': sha, 'size': package.stat().st_size, 'version': expected,
                   'files': len(files)}


def disk_file(path, root):
    # No symlink components, including within the real installed prefix.
    require(path.is_relative_to(root))
    for parent in [path, *path.parents]:
        if parent == root:
            break
        require(not parent.is_symlink())
    info = path.lstat()
    require(stat.S_ISREG(info.st_mode) and info.st_mode & 0o7000 == 0)
    with path.open('rb') as f:
        return info.st_size, stat.S_IMODE(info.st_mode), digest_stream(f, info.st_size)


def exact_bundle_payload(files, bundle):
    """Bind every packaged bundle file to actual built bundle bytes and mode."""
    bundle = Path(bundle).resolve(strict=True)
    actual = {}
    for p in bundle.rglob('*'):
        require(not p.is_symlink())
        if p.is_dir():
            continue
        actual[PREFIX + p.relative_to(bundle).as_posix()] = disk_file(p, bundle)
    require(actual == {k: v for k, v in files.items() if k.startswith(PREFIX)})


def verify_installed(root, selected, other):
    """Compare installed path bytes/modes and ensure opposite-only files gone.

    Does not check dpkg state/version or directory ownership; operator must
    check those separately. No paths enter a receipt.
    """
    root = Path(root).resolve(strict=True)
    if selected:
        require(all(disk_file(root / p, root) == record for p, record in selected.items()))
    for p in other.keys() - selected.keys():
        path = root / p
        require(not path.exists() and not path.is_symlink())
    install_prefix = root / PREFIX.rstrip('/')
    if selected:
        require(install_prefix.is_dir() and not install_prefix.is_symlink())
        observed = set()
        for p in install_prefix.rglob('*'):
            require(not p.is_symlink())
            if not p.is_dir():
                observed.add(p.relative_to(root).as_posix())
        require(observed == {p for p in selected if p.startswith(PREFIX)})
    else:
        require(not install_prefix.exists() and not install_prefix.is_symlink())
    # The entire installed guided directory must vanish on rollback/removal;
    # stale unknown files cannot masquerade as an absent marker payload.
    guided = root / GUIDED_PREFIX.rstrip('/')
    if not any(p.startswith(GUIDED_PREFIX) for p in selected):
        require(not guided.exists() and not guided.is_symlink())


def saved_profile(root):
    """Hash actual two saved Guided files and separate synthetic user sentinel."""
    root = Path(root).resolve(strict=True)
    library = root / 'data/ocf-preview'
    names = ('stillwater-appearance-v1.json', 'labs-paths-v1.json')
    values = [disk_file(library / leaf, root)[2] for leaf in names]
    values.append(disk_file(root / 'data/held-package-sentinel.txt', root)[2])
    require(all(SHA.fullmatch(v) for v in values))
    return tuple(values)


def reviewed_guided_payload(files, source_root, role):
    """Compare every guided asset/notice to exact checked source proof bytes.

    Source checkout identity and pinned HTML CMake configure must already
    have been independently checked. This never accepts a production
    admission-summary or a stripped production protocol as a proof payload.
    """
    require(role in ('baseline', 'guided'))
    actual = {k: v[2] for k, v in files.items() if k.startswith(GUIDED_PREFIX)}
    if role == 'baseline':
        require(not actual)
        return
    root = Path(source_root).resolve(strict=True)
    assets = 'android/app/src/stillwater/assets/'
    expected = {
        'stillwater.html': assets+'stillwater/index.html',
        'light-box.html': assets+'stillwater-light-box/index.html',
        'paths.html': assets+'stillwater-paths/index.html',
        'protocol.js': 'native/guided_desktop/protocol.js',
    }
    for scene in ('stillwater','stillwater-light-box','stillwater-paths'):
        leaves = ['INTEGRATION.md','runtime-receipt.json']
        if scene != 'stillwater':
            leaves += ['OFL-Cormorant.txt','OFL-DM-Sans.txt']
        for leaf in leaves:
            expected[f'notices/{scene}/{leaf}'] = f'docs/third-party/{scene}/{leaf}'
    require(actual == {GUIDED_PREFIX+k: disk_file(root/v,root)[2] for k,v in expected.items()})


def compare_static_layout(baseline, guided):
    # Same actual unmodified launcher, desktop entries, icon and notices.
    require(all(baseline[k] == guided[k] for k in STATIC))
    require(baseline[PREFIX+'ocf_preview'][2] != guided[PREFIX+'ocf_preview'][2])
