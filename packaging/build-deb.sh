#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
bundle=${1:?usage: build-deb.sh FLUTTER_BUNDLE DEBIAN_VERSION OUTPUT_FILE}
version=${2:?missing Debian version}
output=$(realpath -m "${3:?missing output file}")
dpkg --validate-version "$version"
test -f "$bundle/ocf_preview" && test -x "$bundle/ocf_preview"
test -f "$bundle/lib/libocf_engine.so"
readelf -h "$bundle/ocf_preview" | grep -q 'Advanced Micro Devices X86-64'
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
install -d "$temp"/{DEBIAN,usr/bin,usr/lib/ocf-preview,usr/share/applications,usr/share/icons/hicolor/scalable/apps,usr/share/doc/ocf-preview}
cp -a -- "$bundle"/. "$temp/usr/lib/ocf-preview/"
cat > "$temp/usr/bin/ocf-preview" <<'LAUNCHER'
#!/bin/sh
set -eu
if [ "${1:-}" = "--safe-graphics" ]; then
  shift
  export GDK_BACKEND=x11 LIBGL_ALWAYS_SOFTWARE=true
  mesa_vendor=/usr/share/glvnd/egl_vendor.d/50_mesa.json
  if [ -r "$mesa_vendor" ]; then
    export __EGL_VENDOR_LIBRARY_FILENAMES="$mesa_vendor"
  fi
fi
bindir=$(dirname -- "$(readlink -f -- "$0")")
exec "$bindir/../lib/ocf-preview/ocf_preview" "$@"
LAUNCHER
chmod 755 "$temp/usr/bin/ocf-preview"
install -m 644 "$here/packaging/org.ocfproject.ocf.preview.desktop" "$temp/usr/share/applications/"
install -m 644 "$here/packaging/org.ocfproject.ocf.preview.safe-graphics.desktop" "$temp/usr/share/applications/"
install -m 644 "$here/packaging/org.ocfproject.ocf.preview.svg" "$temp/usr/share/icons/hicolor/scalable/apps/"
install -m 644 "$here/LICENSE" "$temp/usr/share/doc/ocf-preview/copyright"
install -m 644 "$here/packaging/linux-safe-graphics.md" "$temp/usr/share/doc/ocf-preview/"
install -m 644 "$here/native/third_party/LICENSE.miniaudio" "$temp/usr/share/doc/ocf-preview/"
install -m 644 "$here/native/third_party/libflac/COPYING.Xiph" "$temp/usr/share/doc/ocf-preview/LICENSE.libFLAC"
install -m 644 "$here/assets/branding/README.md" "$temp/usr/share/doc/ocf-preview/BRANDING.md"
size=$(du -sk "$temp/usr" | cut -f1)
cat > "$temp/DEBIAN/control" <<CONTROL
Package: ocf-preview
Version: $version
Architecture: amd64
Maintainer: Open Consciousness Functions contributors
Installed-Size: $size
Depends: libc6 (>= 2.39), libstdc++6, libgtk-3-0t64, libasound2t64 | libpulse0
Section: sound
Priority: optional
Description: Open Consciousness Functions native preview
 Early test version of the local, offline OCF listening application.
CONTROL
mkdir -p "$(dirname "$output")"
dpkg-deb --root-owner-group --build "$temp" "$output"
