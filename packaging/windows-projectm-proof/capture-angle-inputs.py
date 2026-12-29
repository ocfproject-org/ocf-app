#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Capture source-bound Ninja inputs for held ANGLE DLL review, not license approval."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess

TRIPLET = 'x64-windows-projectm-release'
REGISTRY = '7147ac1294ef9647e8679e1183ac440a5d0a63b7'
TARGETS = ('libEGL.dll', 'libGLESv2.dll')
MAX_OUTPUT = 64 << 20


def digest(path):
    with path.open('rb') as stream:
        h = hashlib.sha256()
        for block in iter(lambda: stream.read(1 << 20), b''):
            h.update(block)
    return h.hexdigest()


def query(ninja, build, *args):
    # Ninja tools inspect the existing build graph, never invoke build targets.
    raw = subprocess.check_output([str(ninja), '-C', str(build), '-t', *args],
                                  stderr=subprocess.DEVNULL, timeout=180)
    if len(raw) > MAX_OUTPUT:
        raise ValueError('Ninja graph exceeded bound')
    return raw.decode('utf-8', errors='strict').splitlines()


def dependency_groups(lines):
    """Ninja deps reports recorded compiler includes; preserve missing/STALE evidence."""
    groups = {}
    key = None
    for line in lines:
        if not line.strip():
            continue
        header = re.fullmatch(r'(.+): #deps (\d+), deps mtime \d+ \((VALID|STALE)\)', line)
        if header:
            key, count, state = header.groups()
            key = key.replace('\\', '/')
            if key in groups:
                raise ValueError('Duplicate compiler dependency group')
            groups[key] = {'count': int(count), 'state': state, 'paths': []}
        elif line.startswith('    ') and key is not None:
            groups[key]['paths'].append(line.strip())
        else:
            raise ValueError('Unrecognized compiler dependency record')
    if any(len(row['paths']) != row['count'] for row in groups.values()):
        raise ValueError('Incomplete compiler dependency group')
    return groups


def locate_target(build, targets, name):
    # CMake may provide a phony alias, in addition to the actual DLL output.
    candidates = []
    for line in targets:
        path, sep, rule = line.rpartition(': ')
        if not sep or rule == 'phony':
            continue
        p = Path(path)
        if p.name.casefold() != name.casefold() or p.is_absolute():
            continue
        actual = (build / p).resolve()
        if actual.is_relative_to(build) and actual.is_file():
            candidates.append((path, actual))
    if len(candidates) != 1:
        raise ValueError('Expected a unique built target: ' + name)
    return candidates[0]


def classify_system_library(path, sdk_root, vs_root):
    """Identify only actual SDK/toolchain library bytes under verified roots.

    An unresolved path, header, other executable or unrecognized relative
    shape is deliberately left unclassified. Never export runner paths,
    source from outside the verified roots, or proprietary library bytes.
    """
    if not path.is_file():
        return None
    for root, family, pattern in (
        (sdk_root, 'windows-sdk-library',
         r'Lib/[0-9]+(?:\.[0-9]+){3}/(?:um|ucrt)/x64/[A-Za-z0-9_.-]+\.lib'),
        (vs_root, 'msvc-toolchain-library',
         r'VC/Tools/MSVC/[0-9]+(?:\.[0-9]+){2,3}/lib/x64/[A-Za-z0-9_.-]+\.lib'),
    ):
        if root is None or not path.is_relative_to(root):
            continue
        relative = path.relative_to(root).as_posix()
        if re.fullmatch(pattern, relative, re.IGNORECASE):
            return family, relative, digest(path)
    return None


# Only recognize exact standard SDK/compiler header paths below the same
# independently verified toolchain roots. These are provenance witnesses,
# not permission to distribute the proprietary headers or libraries.
def classify_system_header(path, sdk_root, vs_root):
    if not path.is_file():
        return None
    for root, family, pattern in (
        (sdk_root, 'windows-sdk-header',
         r'Include/[0-9]+(?:\.[0-9]+){3}/(?:shared|um|ucrt|winrt|cppwinrt)/[A-Za-z0-9_./+-]+\.(?:h|hpp|inl|inc|idl)'),
        (vs_root, 'msvc-toolchain-header',
         r'VC/Tools/MSVC/[0-9]+(?:\.[0-9]+){2,3}/include/[A-Za-z0-9_./+-]+\.(?:h|hpp|inl|inc|idl)'),
    ):
        if root is None or not path.is_relative_to(root):
            continue
        relative = path.relative_to(root).as_posix()
        if re.fullmatch(pattern, relative, re.IGNORECASE):
            return family, relative, digest(path)
    return None


def installed_port_inputs(install_root, registry_root, name, version):
    """Exact pinned package ownership, not filename-based inference."""
    root = install_root.resolve(strict=True)
    port = json.loads((registry_root / 'ports' / name / 'vcpkg.json').read_text(encoding='utf-8'))
    versions = [port[k] for k in ('version', 'version-string', 'version-semver', 'version-date') if k in port]
    if port.get('name') != name or len(versions) != 1 or versions[0] != version:
        raise ValueError('Wrong pinned port identity: ' + name)
    lists = list((root / 'vcpkg/info').glob(name + '_*_' + TRIPLET + '.list'))
    if len(lists) != 1 or not lists[0].is_file() or not lists[0].resolve().is_relative_to(root):
        raise ValueError('Expected one actual installed ownership record: ' + name)
    if not re.fullmatch(re.escape(name + '_' + version) + r'(?:#[0-9]+)?_' + re.escape(TRIPLET) + r'\.list', lists[0].name):
        raise ValueError('Wrong installed ownership version: ' + name)
    owned = {}
    for row in lists[0].read_text(encoding='utf-8').splitlines():
        pattern = re.escape(TRIPLET) + r'/(?:include/[A-Za-z0-9_.+/-]+\.(?:h|hpp)|lib/[A-Za-z0-9_.+-]+\.lib)'
        if not re.fullmatch(pattern, row, re.IGNORECASE):
            continue
        if any(part in {'', '.', '..'} for part in row.split('/')):
            raise ValueError('Noncanonical installed ownership record')
        absolute = (root / row).resolve(strict=True)
        if not absolute.is_relative_to(root) or not absolute.is_file() or absolute in owned:
            raise ValueError('Invalid or duplicate installed input')
        owned[absolute] = row
    if not owned:
        raise ValueError('No actual owned header or library files')
    return owned


def installed_zlib_inputs(install_root, registry_root):
    return installed_port_inputs(install_root, registry_root, 'zlib', '1.3.2')


def installed_angle_dependency_inputs(install_root, registry_root):
    # Exact installed target dependencies from the pinned ANGLE port manifest.
    # Host codegen ports are not native header/library ownership candidates.
    expected = {'zlib': '1.3.2', 'egl-registry': '2025-05-27', 'opengl-registry': '2026-01-26'}
    angle = json.loads((registry_root / 'ports/angle/vcpkg.json').read_text(encoding='utf-8'))
    if angle.get('name') != 'angle' or angle.get('version-string') != 'chromium_7258' or angle.get('port-version') != 2:
        raise ValueError('Wrong pinned ANGLE port identity')
    if {dep for dep in angle['dependencies'] if isinstance(dep, str)} != set(expected):
        raise ValueError('Unexpected pinned ANGLE target dependency set')
    owned = {}
    for name, version in expected.items():
        for path, identity in installed_port_inputs(install_root, registry_root, name, version).items():
            if path in owned:
                raise ValueError('Ambiguous installed dependency ownership')
            owned[path] = (name, identity)
    return owned


def unknown_input_shape(raw, path, sdk_root, vs_root, staged_root, native_install_root=None):
    """Bounded categories only; never reveal arbitrary external basenames or paths."""
    scope = 'outside-known-roots'
    for root, name in ((sdk_root, 'sdk'), (vs_root, 'vs'), (staged_root, 'staged-prefix'), (native_install_root, 'native-install')):
        if root is not None and path.is_relative_to(root):
            scope = name
            break
    suffix = path.suffix.casefold().lstrip('.')
    if suffix not in {'h', 'hpp', 'inl', 'inc', 'idl', 'lib', 'obj', 'o', 'dll', 'exe', 'cmake', 'txt', 'rsp', 'c', 'cc', 'cpp'}:
        suffix = 'other'
    kind = 'file' if path.is_file() else 'directory' if path.is_dir() else 'missing'
    absolute = 'absolute' if Path(raw).is_absolute() else 'relative'
    return '/'.join((scope, kind, absolute, suffix))


def capture(ninja, build, source_root, registry_root, installed, target_names=TARGETS,
            *, sdk_root=None, vs_root=None, native_install_root=None):
    build, source_root, registry_root, installed = (
        p.resolve(strict=True) for p in (build, source_root, registry_root, installed))
    sdk_root = sdk_root.resolve(strict=True) if sdk_root is not None else None
    vs_root = vs_root.resolve(strict=True) if vs_root is not None else None
    owned_dependencies = installed_angle_dependency_inputs(native_install_root, registry_root) if native_install_root is not None else {}
    target_rows = query(ninja, build, 'targets', 'all')
    deps = dependency_groups(query(ninja, build, 'deps'))
    results = {}
    for name in target_names:
        target, binary = locate_target(build, target_rows, name)
        binary_sha = digest(binary)
        if digest(installed / name) != binary_sha:
            raise ValueError('Built and staged target bytes differ: ' + name)
        paths = query(ninja, build, 'inputs', target)
        if not paths:
            raise ValueError('No actual target inputs')
        objects = sorted({p.replace('\\', '/') for p in paths
                          if p.lower().endswith(('.obj', '.o'))})
        if not objects:
            raise ValueError('No reachable compiled objects')
        missing = sum(p not in deps for p in objects)
        stale = sum(deps[p]['state'] != 'VALID' for p in objects if p in deps)
        inputs = set(paths)
        for p in objects:
            if p in deps:
                inputs.update(deps[p]['paths'])
        identities = {}
        categories = {}
        system_libraries = {}
        system_headers = {}
        unknown_shapes = {}
        installed_dependency_hashes = {}
        for raw in sorted(inputs):
            path = Path(raw)
            if not path.is_absolute():
                path = build / path
            path = path.resolve()
            # Do not export raw system/runner paths, toolchain or generated object bytes.
            if path.is_relative_to(source_root) and path.is_file():
                relative = path.relative_to(source_root).as_posix()
                if not re.fullmatch(r'[A-Za-z0-9_.+ /@-]+', relative):
                    raise ValueError('Unexpected source path characters')
                identities[relative] = digest(path)
                group = ('/'.join(relative.split('/')[:2]) if relative.startswith('third_party/')
                         else relative.split('/')[0])
                categories[group] = categories.get(group, 0) + 1
            elif path in owned_dependencies:
                package, relative = owned_dependencies[path]
                installed_dependency_hashes[package + '/' + relative] = digest(path)
                category = 'installed-' + package + '-input'
                categories[category] = categories.get(category, 0) + 1
            elif path.is_relative_to(build):
                categories['build-or-generated'] = categories.get('build-or-generated', 0) + 1
            elif path.is_relative_to(registry_root):
                categories['other-registry-input'] = categories.get('other-registry-input', 0) + 1
            else:
                system = classify_system_library(path, sdk_root, vs_root)
                header = classify_system_header(path, sdk_root, vs_root) if system is None else None
                if system is None and header is None:
                    categories['external-unclassified'] = categories.get('external-unclassified', 0) + 1
                    shape = unknown_input_shape(raw, path, sdk_root, vs_root, installed.parent, native_install_root)
                    unknown_shapes[shape] = unknown_shapes.get(shape, 0) + 1
                else:
                    family, relative, sha = system or header
                    key = family + '/' + relative
                    (system_libraries if system is not None else system_headers)[key] = sha
                    categories[family] = categories.get(family, 0) + 1
        if not identities:
            raise ValueError('No identifiable pinned ANGLE source inputs')
        results[name] = {'binary_sha256': binary_sha, 'reachable_objects': len(objects),
                         'missing_compiler_deps': missing, 'stale_compiler_deps': stale,
                         'categorized_input_counts': categories, 'source_files': identities,
                         'external_system_library_hashes': system_libraries,
                         'external_system_header_hashes': system_headers,
                         'external_unclassified_shapes': unknown_shapes,
                         'installed_dependency_hashes': installed_dependency_hashes}
    return {'schema': 1, 'status': 'held-ninja-input-witness-only',
            'distribution_authorized': False, 'targets': results}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--vcpkg', required=True, type=Path)
    parser.add_argument('--prefix', required=True, type=Path)
    parser.add_argument('--native-build', required=True, type=Path)
    parser.add_argument('--sdk-root', required=True, type=Path)
    parser.add_argument('--vs-root', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    if os.name != 'nt' or os.environ.get('RUNNER_OS') != 'Windows' or os.environ.get('RUNNER_ARCH') != 'X64':
        raise ValueError('Expected disposable hosted Windows x64')
    scratch = Path(os.environ['RUNNER_TEMP']).resolve(strict=True)
    vcpkg, prefix, native_build = (p.resolve(strict=True) for p in (args.vcpkg, args.prefix, args.native_build))
    if not all(p.is_relative_to(scratch) for p in (vcpkg, prefix, native_build, args.output.resolve())):
        raise ValueError('Expected isolated runner scratch')
    if subprocess.check_output(['git', '-C', str(vcpkg), 'rev-parse', 'HEAD'],
                               text=True, timeout=30).strip() != REGISTRY:
        raise ValueError('Wrong pinned registry')
    build = vcpkg / 'buildtrees' / 'angle' / (TRIPLET + '-rel')
    cache = (build / 'CMakeCache.txt').read_text(encoding='utf-8')
    def entry(key):
        values = re.findall(r'^' + key + r':[^=]+=(.+)$', cache, re.MULTILINE)
        if len(values) != 1:
            raise ValueError('Expected one exact CMake cache entry: ' + key)
        return Path(values[0].strip()).resolve(strict=True)
    source = entry('CMAKE_HOME_DIRECTORY')
    if not source.is_relative_to(vcpkg / 'buildtrees' / 'angle' / 'src'):
        raise ValueError('Unexpected ANGLE source root')
    ninja = entry('CMAKE_MAKE_PROGRAM')
    if ninja.name.casefold() != 'ninja.exe':
        raise ValueError('Expected the actual configured Ninja executable')
    sdk, vs = (p.resolve(strict=True) for p in (args.sdk_root, args.vs_root))
    if not (sdk / 'Lib').is_dir() or not (vs / 'VC' / 'Tools' / 'MSVC').is_dir():
        raise ValueError('Expected installed Windows SDK and verified VS toolchain roots')
    native_install = (native_build / 'vcpkg_installed').resolve(strict=True)
    if not native_install.is_relative_to(native_build):
        raise ValueError('Unexpected actual native install root')
    for name in TARGETS:
        if digest(native_install / TRIPLET / 'bin' / name) != digest(prefix / 'bin' / name):
            raise ValueError('Actual native install and staged target bytes differ')
    result = capture(ninja, build, source, vcpkg, prefix / 'bin',
                     sdk_root=sdk, vs_root=vs, native_install_root=native_install)
    result['registry'] = REGISTRY
    result['source'] = subprocess.check_output(['git', 'rev-parse', 'HEAD'],
                                               text=True, timeout=30).strip()
    if not re.fullmatch('[a-f0-9]{40}', result['source']):
        raise ValueError('App source identity invalid')
    with args.output.open('x', encoding='utf-8', newline='\n') as stream:
        json.dump(result, stream, indent=2, sort_keys=True)
        stream.write('\n')
    print('Held actual Ninja input witness:', digest(args.output))


if __name__ == '__main__':
    main()
