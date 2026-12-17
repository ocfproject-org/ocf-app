#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Reject release fragment names/copy that would stop delivery before building."""
import runpy
from pathlib import Path

HERE = Path(__file__).resolve().parent
rules = runpy.run_path(str(HERE / 'render-github-prerelease-notes.py'))
directory = HERE.parent / rules['FRAGMENTS']
errors = []
for fragment in sorted(directory.iterdir()):
    if fragment.name == '.gitkeep':
        continue
    if not rules['FILENAME'].fullmatch(fragment.name) or fragment.is_symlink() or not fragment.is_file():
        errors.append(f'{fragment.name}: invalid release fragment path')
        continue
    try:
        rules['read_line'](fragment.read_bytes())
        rules['read_line'](fragment.read_bytes(), github=False)
    except (ValueError, UnicodeError) as error:
        errors.append(f'{fragment.name}: {error}')
if errors:
    raise SystemExit('\n'.join(errors))
print('Verified all release fragment names and content.')
