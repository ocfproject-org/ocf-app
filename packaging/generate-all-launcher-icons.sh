#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Regenerate all launcher icon source assets from one vector.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
python3 packaging/generate-ocf-wordmark-icons.py
python3 packaging/generate-launcher-icons.py
python3 packaging/generate-apple-launcher-icons.py
python3 - <<'PY'
from pathlib import Path
import hashlib
base = Path('android/app/src/main/res')
files = [Path('assets/branding/ocf-cosmic-path-original.svg'),
         Path('packaging/org.ocfproject.ocf.preview.svg'),
         Path('assets/branding/ocf-app-icon-1024.png'),
         Path('assets/branding/ocf-app-icon-full-1024.png'),
         Path('windows/runner/resources/app_icon.ico')]
files += sorted(base.glob('mipmap-*/ic_launcher.png'))
for name in ('ocf_icon_background','ocf_icon_foreground','ocf_icon_monochrome'):
    files += sorted(base.glob(f'drawable-*/{name}.png'))
Path('assets/branding/launcher-icons.sha256').write_text(''.join(f'{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.as_posix()}\n' for p in files))
PY
