#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
bundle=${1:?usage: build-deb.sh FLUTTER_BUNDLE DEBIAN_VERSION OUTPUT_FILE [PINNED_PROJECTM_PREFIX]}
version=${2:?missing Debian version}
output=$(realpath -m "${3:?missing output file}")
die() {
  printf 'OCF Debian package: %s\n' "$*" >&2
  exit 1
}
dpkg --validate-version "$version" || die "Invalid Debian version: $version"
[[ -f "$bundle/ocf_preview" && -x "$bundle/ocf_preview" ]] || die 'Missing executable Flutter runner.'
test -f "$bundle/lib/libocf_engine.so" || die 'Missing bundled OCF audio engine.'
runner_header=$(readelf -h "$bundle/ocf_preview") || die 'Cannot read Flutter runner ELF header.'
[[ "$runner_header" == *'Advanced Micro Devices X86-64'* ]] || die 'Flutter runner is not x86-64.'
dynamic=$(readelf -d "$bundle/ocf_preview") || die 'Cannot read Flutter runner ELF dependencies.'
unwinder_dependency=
if [[ $dynamic == *'[libgcc_s.so.1]'* ]]; then unwinder_dependency=', libgcc-s1'; fi
projectm_prefix=${4:-}
guided_dependencies=
guided_production=false
guided_candidate=false
case "${5:-}" in
  '') ;;
  --guided-production) guided_production=true ;;
  --guided-held-candidate) guided_candidate=true ;;
  *) die 'Unknown guided production option.' ;;
esac
[[ $# -le 5 ]] || die 'Unexpected package arguments.'
[[ -z ${OCF_DESKTOP_GUIDED_HOST_PROOF:-} ]] || die 'Production package cannot contain guided host proof.'
if [[ "$guided_production" == true || "$guided_candidate" == true ]]; then
  [[ "${OCF_DESKTOP_LOCALE_PAYLOAD:-}" == 1 && "${OCF_OFFICIAL_GITHUB_LINUX_DEB:-}" == 1 ]] || die 'Exact ordinary guided source staging required.'
  if [[ "$guided_production" == true ]]; then
    [[ "${OCF_DESKTOP_GUIDED_PRODUCTION:-}" == 1 && -z ${OCF_DESKTOP_GUIDED_HELD_CANDIDATE:-} ]] || die 'Exact ordinary guided production staging required.'
    python3 "$here/packaging/guided-desktop-production.py" bundle --channel github-linux-deb --bundle "$bundle"
  else
    [[ "${OCF_DESKTOP_GUIDED_HELD_CANDIDATE:-}" == 1 && -z ${OCF_DESKTOP_GUIDED_PRODUCTION:-} &&
       $(basename "$output") == ocf-held-guided_*.deb && ! -e "$output" && ! -L "$output" ]] || die 'Held guided candidate needs fresh non-release output.'
    python3 "$here/packaging/guided-desktop-production.py" candidate-bundle --channel github-linux-deb --bundle "$bundle"
  fi
  for dependency in libwebkit2gtk-4.1.so.0 libjavascriptcoregtk-4.1.so.0; do
    [[ $dynamic == *"[$dependency]"* ]] || die "Guided linked runtime dependency missing: $dependency"
  done
  guided_dependencies=', libwebkit2gtk-4.1-0 (>= 2.40), libjavascriptcoregtk-4.1-0 (>= 2.40)'
else
  [[ -z ${OCF_DESKTOP_GUIDED_PRODUCTION:-} && -z ${OCF_DESKTOP_GUIDED_ADMISSION_RECORD:-} &&
     -z ${OCF_DESKTOP_GUIDED_ADMISSION_SIGNATURE:-} && -z ${OCF_DESKTOP_GUIDED_HELD_CANDIDATE:-} &&
     -z ${OCF_DESKTOP_GUIDED_BUILD_REVIEW:-} ]] || die 'Guided production requires explicit package option.'
  [[ ! -e "$bundle/data/ocf_guided" && ! -L "$bundle/data/ocf_guided" ]] || die 'Ordinary installer rejects marked/stale guided assets.'
  if grep -aFq 'org.ocfproject.ocf/desktop-guided-native' "$bundle/ocf_preview"; then
    die 'Ordinary installer rejects marked native desktop host.'
  elif [[ $? != 1 ]]; then
    die 'Cannot inspect ordinary native desktop host identity.'
  fi
  [[ $dynamic != *'[libwebkit2gtk-4.1.so.0]'* ]] || die 'Unmarked package cannot contain guided native browser host.'
fi
projectm_pin=4967dc003e5206d7df3ff447287f7609c47d2343
projectm_eval_pin=e8c311e86f4d8c082e96e02b6a33525034eee6d4
visualizer_dependencies=
if [[ $dynamic == *'[libprojectM-4.so.4]'* ]]; then
  test -n "$projectm_prefix" || {
    echo "A projectM-enabled bundle requires the matching pinned source/build prefix." >&2
    exit 1
  }
  viz_lib="$bundle/lib/libprojectM-4.so.4"
  projectm_src="$projectm_prefix/src"
  projectm_eval_src="$projectm_src/vendor/projectm-eval"
  [[ -f "$viz_lib" && ! -L "$viz_lib" ]] ||
    die 'Missing real projectM shared library file in Flutter bundle (symlinks are not accepted).'
  renderer_head=$(git -C "$projectm_src" rev-parse --verify HEAD) || die 'Cannot inspect the projectM source checkout.'
  [[ "$renderer_head" == "$projectm_pin" ]] ||
    die "Unexpected projectM source revision: $renderer_head (expected $projectm_pin)."
  evaluator_head=$(git -C "$projectm_eval_src" rev-parse --verify HEAD) || die 'Cannot inspect the projectM evaluator checkout.'
  [[ "$evaluator_head" == "$projectm_eval_pin" ]] ||
    die "Unexpected projectM evaluator revision: $evaluator_head (expected $projectm_eval_pin)."
  source "$here/packaging/linux-projectm-source-status.sh"
  dirty=0
  ocf_projectm_clean_source "$projectm_src" renderer 'after Flutter / before packaging' || dirty=1
  ocf_projectm_clean_source "$projectm_eval_src" evaluator 'after Flutter / before packaging' || dirty=1
  [[ $dirty == 0 ]] || die 'The pinned projectM source working tree is modified.'
  built_lib="$projectm_prefix/build/src/libprojectM/libprojectM-4.so.4.1.8"
  test -f "$built_lib" || die 'Missing library from the pinned projectM build.'
  if ! cmp -s "$viz_lib" "$built_lib"; then
    sha256sum "$built_lib" "$viz_lib" >&2
    die 'Bundled projectM library differs byte-for-byte from the pinned build.'
  fi
  library_dynamic=$(readelf -d "$viz_lib") || die 'Cannot read bundled projectM library ELF metadata.'
  [[ $library_dynamic == *SONAME*'[libprojectM-4.so.4]'* ]] ||
    die 'Bundled projectM library has an unexpected SONAME.'
  for dependency in libcurl.so.4 libarchive.so.13 libEGL.so.1 libGLESv2.so.2; do
    if [[ $dynamic != *"[$dependency]"* ]]; then
      printf '%s\n' "$dynamic" | grep -F '(NEEDED)' >&2 || true
      die "Flutter runner is missing shared dependency $dependency."
    fi
  done
  visualizer_dependencies=', libegl1, libgles2, libcurl4t64, libarchive13t64, ca-certificates'
elif [[ -n $projectm_prefix || -e "$bundle/lib/libprojectM-4.so.4" ]]; then
  echo "Do not add projectM source or a stale projectM library to the standard bundle." >&2
  exit 1
fi
sources_dependencies=
if [[ -n ${OCF_DESKTOP_SOURCES_BUNDLE:-} ]]; then
  python3 "$here/packaging/audio-sources/stage-desktop-sources.py" --prepared "$OCF_DESKTOP_SOURCES_BUNDLE" --target linux-x64
  cmp -s "$bundle/lib/libocf_desktop_audio_sources.so" "$OCF_DESKTOP_SOURCES_BUNDLE/libocf_desktop_audio_sources.so" || die 'Staged Sources bridge differs from verified native SDK bytes.'
  cmp -s "$bundle/data/ocf_audio_sources_notices/bridge-receipt.json" "$OCF_DESKTOP_SOURCES_BUNDLE/bridge-receipt.json" || die 'Sources bridge notices receipt missing.'
  bridge_dynamic=$(readelf -d "$bundle/lib/libocf_desktop_audio_sources.so") || die 'Cannot inspect desktop Sources bridge.'
  [[ $bridge_dynamic == *'[libsecret-1.so.0]'* ]] || die 'Linux Sources bridge lacks actual OS Secret Service dependency.'
  sources_dependencies=', libsecret-1-0, ca-certificates'
else
  [[ ! -e "$bundle/lib/libocf_desktop_audio_sources.so" && ! -e "$bundle/data/ocf_audio_sources_notices" ]] || die 'Refusing stale desktop Sources bridge in an unmarked package.'
fi
bash "$here/packaging/check-linux-unwinder.sh" "$bundle"
# The optional Original gallery installs upstream assets in the app's private data
# only after the user opens Eyes Open; no redistributable package contains them.
if test -n "$(find "$bundle" \( -iname '*.milk' -o -iname 'Milkdrop-Original' -o -iname '.milkdrop-*' -o -iname 'presets-milkdrop-*' -o -iname 'textures' \) -print -quit)"; then
  echo "Original preset assets must not be bundled." >&2
  exit 1
fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
temp="$work/package"
scratch="$work/projectm-source"
mkdir "$scratch"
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
if [[ -n $visualizer_dependencies ]]; then
  docs="$temp/usr/share/doc/ocf-preview"
  install -m 644 "$projectm_src/LICENSE.txt" "$docs/LICENSE.projectM"
  install -m 644 "$projectm_src/AUTHORS.txt" "$docs/AUTHORS.projectM"
  # These are the exact versioned renderer source trees, not downloaded preset packs.
  git -C "$projectm_src" archive "$projectm_pin" -- . ':(exclude)presets/tests' ':(exclude)tests' > "$scratch/projectm-source.tar"
  git -C "$projectm_eval_src" archive --prefix=vendor/projectm-eval/ "$projectm_eval_pin" > "$scratch/projectm-eval-source.tar"
  tar --concatenate --file="$scratch/projectm-source.tar" "$scratch/projectm-eval-source.tar"
  # Refuse unexpected preset/media archives in bundled source as well.
  tar -tf "$scratch/projectm-source.tar" > "$scratch/projectm-source-members"
  if grep -Eiq '(^|/)(Milkdrop-Original|presets-milkdrop-[^/]+)(/|$)|\.(milk|zip)$' "$scratch/projectm-source-members"; then
    echo "Unexpected preset assets in projectM source archive." >&2
    exit 1
  fi
  gzip -n -c "$scratch/projectm-source.tar" > "$docs/projectM-4.1.8-source.tar.gz"
  cat > "$docs/projectM-visualizer.md" <<NOTICE
# Optional Eyes Open: projectM renderer
This build uses projectM 4.1.8 under the GNU Lesser General Public License 2.1.
See LICENSE.projectM and AUTHORS.projectM beside this note.
The bundled source archive includes the exact unmodified renderer and its evaluator;
the projectM commit is $projectm_pin and the evaluator commit is $projectm_eval_pin.
Upstream test fixtures and the test directory are not part of this renderer build.

Build the replaceable shared library from that archive on Ubuntu/Pop!_OS 24.04:
\`cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DENABLE_GLES=ON -DENABLE_SYSTEM_PROJECTM_EVAL=OFF -DCMAKE_DISABLE_FIND_PACKAGE_FLEX=TRUE -DCMAKE_DISABLE_FIND_PACKAGE_BISON=TRUE -DENABLE_PLAYLIST=OFF -DENABLE_INSTALL=OFF -DBUILD_TESTING=OFF\`
then \`cmake --build build\`. A user can substitute an ABI-compatible
\`libprojectM-4.so.4\` in an extracted bundle's \`usr/lib/ocf-preview/lib/\` directory.
No downloaded Original/MilkDrop presets or textures are included. The optional
gallery only retrieves separately pinned upstream archives on first use.
NOTICE
fi
size=$(du -sk "$temp/usr" | cut -f1)
cat > "$temp/DEBIAN/control" <<CONTROL
Package: ocf-preview
Version: $version
Architecture: amd64
Maintainer: Open Consciousness Functions contributors
Installed-Size: $size
Depends: libc6 (>= 2.39), libstdc++6$unwinder_dependency, libgtk-3-0t64, libasound2t64 | libpulse0, ffmpeg$visualizer_dependencies$guided_dependencies$sources_dependencies
Section: sound
Priority: optional
Description: Open Consciousness Functions native preview
 Early test version of the local, offline OCF listening application.
CONTROL
mkdir -p "$(dirname "$output")"
candidate="$work/candidate.deb"
dpkg-deb --root-owner-group --build "$temp" "$candidate"
bash "$here/packaging/check-deb-layout.sh" "$candidate"
if [[ "$guided_production" == true ]]; then
  python3 "$here/packaging/guided-desktop-production.py" artifact --channel github-linux-deb --artifact "$candidate" --role deb
fi
mv -- "$candidate" "$output"
