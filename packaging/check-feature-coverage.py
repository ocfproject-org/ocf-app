#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Check that newly announced features have linked user-facing documentation."""

import argparse
import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FRAGMENTS = 'release-notes/fragments/'
SCREENSHOTS = Path('docs/screenshots')


def validate(base=None, title=""):
    entries = json.loads((ROOT / 'docs/feature-coverage.json').read_text())
    readme = (ROOT / 'README.md').read_text()
    features = readme.partition('## What you can do')[2].split('\n## ', 1)[0]
    help_source = (ROOT / 'lib/listening_help.dart').read_text()
    assets = (ROOT / 'pubspec.yaml').read_text().splitlines()
    errors = []
    if base:
        names = subprocess.check_output(
            ['git', 'diff', '--name-only', '--diff-filter=A', base, 'HEAD',
             '--', FRAGMENTS + 'feature-*.txt'],
            cwd=ROOT, text=True,
        ).splitlines()
        if re.match(r'^feat(?:\([^)]+\))?!?:', title) and not names:
            errors.append('Feature PRs need a new feature- release fragment')
        for path in names:
            if Path(path).name not in entries:
                errors.append(f'{path}: add a docs/feature-coverage.json entry')
    for name, item in entries.items():
        if not re.fullmatch(r'feature-[a-z0-9-]+\.txt', name) or not (ROOT / FRAGMENTS / name).is_file():
            errors.append(f'{name}: missing or invalid feature release fragment')
        if not item['name'].strip() or item['name'] not in features:
            errors.append(f'{name}: feature name not found in README')
        topic = item['help_id']
        if not topic or not re.search(r"['\"]" + re.escape(topic) + r"['\"]", help_source):
            errors.append(f'{name}: in-app help topic not found')
        if not item['capture'].strip() or not item['screenshots']:
            errors.append(f'{name}: record screenshot paths and capture details')
        for image in item['screenshots']:
            path = Path(image)
            if path.parent != SCREENSHOTS or path.suffix != '.png':
                errors.append(f'{name}: invalid screenshot path {image}')
                continue
            with_image = ROOT / path
            if not with_image.is_file() or with_image.is_symlink():
                errors.append(f'{name}: missing screenshot {image}')
                continue
            with with_image.open('rb') as stream:
                valid_png = stream.read(8) == b'\x89PNG\r\n\x1a\n'
            if not valid_png or image not in readme:
                errors.append(f'{name}: screenshot is not a PNG linked from README: {image}')
        image = item.get('in_app_screenshot')
        if image and (image not in item['screenshots'] or image not in help_source or
                      f'    - {image}' not in assets):
            errors.append(f'{name}: in-app screenshot is not linked and bundled')
    return errors


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--base', help='Pull request base commit')
    parser.add_argument('--title', default='', help='Pull request title')
    args = parser.parse_args()
    issues = validate(args.base, args.title)
    if issues:
        raise SystemExit('\n'.join(issues))
    print('Verified feature documentation links and screenshot sources.')
