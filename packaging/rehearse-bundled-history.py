#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Create a frozen changelog fixture without writing anything to GitHub."""
import argparse
from importlib import import_module
from pathlib import Path

from bundled_history_snapshot import freeze_bundled_changelog
from release_plan_receipt import LINE, frozen_plan

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("source")
parser.add_argument("previous")
parser.add_argument("version")
args = parser.parse_args()
render_notes = import_module("render-github-prerelease-notes").render
opts = (Path.cwd(), args.previous, args.source, args.version)
public = render_notes(*opts).encode("utf-8")
bundle = render_notes(*opts, bundled=True).encode("utf-8")
bundle += b"\n## Frozen release rehearsal\n\n- Snapshot fixture: exact packaged bytes required.\n"
_, plan = frozen_plan(f"v{args.version}", args.source, None, lambda: args.previous,
                      lambda _: (public, bundle))
print(f"bundled-sha256={LINE.fullmatch(plan)[5]}")
print(f"bundled-plan={plan}")
print(f"bundled-snapshot={freeze_bundled_changelog(bundle, plan)}")
