#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Reject release fragment names/copy that would stop delivery before building."""
import argparse
import runpy
import reviewed_release_fragments as review
from pathlib import Path

HERE = Path(__file__).resolve().parent
rules = runpy.run_path(str(HERE / 'render-github-prerelease-notes.py'))
directory = HERE.parent / rules['FRAGMENTS']
cli = argparse.ArgumentParser(description=__doc__)
cli.add_argument("--base")
cli.add_argument("--source")
args = cli.parse_args()
if bool(args.base) != bool(args.source):
    cli.error("--base and --source must be provided together")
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
try:
    review.load(HERE.parent)
    if args.base:
        rules['validate_review_change'](HERE.parent, args.base, args.source)
except (ValueError, OSError, UnicodeError) as error:
    errors.append(str(error))
if errors:
    raise SystemExit('\n'.join(errors))
print('Verified all release fragment names and content.')
