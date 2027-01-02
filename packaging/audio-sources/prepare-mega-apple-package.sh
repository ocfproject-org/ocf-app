#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Real, source-pinned read-only SDK build using official public Apple triplets.
# No account, folder access, signer, private Apple headers or iOS binary reuse.
set -euo pipefail
root=$(cd "${1:?Supply product root}" && pwd)
request=${2:-all}
test "$(uname -s)" = Darwin
host=$(uname -m);case "$host" in arm64) host_triplet=arm64-osx;; x86_64) host_triplet=x64-osx;; *) exit 2;; esac
here="$root/packaging/apple/apple-sources-proof"
stage="$root/native/audio_sources/staged-mega-sdk"
notices="$root/native/audio_sources/apple/GeneratedSDKNotices"
sdk_sha=c9b4bb1648595a27a566f0854694332bca58dd78
vcpkg_sha=9e593bb18ea69cc5095e012465dcd675a822ed0d
targets=()
case "$request" in
  ios-device) targets=(iphoneos:arm64);;
  ios-simulator) targets=("iphonesimulator:$host");;
  macos-host) targets=("macosx:$host");;
  macos-universal) targets=(macosx:arm64 macosx:x86_64);;
  all) targets=(iphoneos:arm64 "iphonesimulator:$host" macosx:arm64 macosx:x86_64);;
  *) echo 'Unknown Apple source build target' >&2;exit 2;;
esac
test ! -L "$stage" && test ! -L "$notices"
if [[ -d "$stage" ]]; then
  python3 -I - "$stage" "$notices" "$sdk_sha" "$vcpkg_sha" "${targets[@]}" <<'PY'
import json,hashlib,sys,pathlib
stage,notices=map(pathlib.Path,sys.argv[1:3]);r=json.loads((stage/'receipt.json').read_bytes())
assert r['sdk_revision']==sys.argv[3] and r['vcpkg_revision']==sys.argv[4] and set(sys.argv[5:])<=set(r['slices'])
xc=stage/'OCFAppleSourceTransport.xcframework'
assert {str(p.relative_to(xc)) for p in xc.rglob('*') if p.is_file()}==set(r['xcframework_files'])
assert {str(p.relative_to(notices)) for p in notices.rglob('*') if p.is_file()}==set(r['notice_files'])
assert not any(p.is_symlink() for p in xc.rglob('*')) and not any(p.is_symlink() for p in notices.rglob('*'))
for n,h in r['xcframework_files'].items():assert hashlib.sha256((stage/'OCFAppleSourceTransport.xcframework'/n).read_bytes()).hexdigest()==h
for n,h in r['notice_files'].items():assert hashlib.sha256((notices/n).read_bytes()).hexdigest()==h
print(json.dumps(r))
PY
  exit 0
fi
test ! -e "$notices"
work=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/ocf-apple-sources-sdk.XXXXXXXX")
phase=checkout
failure() {
  rc=$?
  echo "Apple Sources stage failure: $phase ($rc)" >&2
  diagnostics="${RUNNER_TEMP:-/tmp}/apple-source-sdk-failure"
  mkdir -p "$diagnostics"
  python3 -I "$here/capture-dependency-failure.py" "$work" "$diagnostics" "$phase"
  rm -rf -- "$work"
  exit "$rc"
}

trap failure ERR
trap 'rm -rf -- "$work"' EXIT
export GIT_TERMINAL_PROMPT=0 VCPKG_DISABLE_METRICS=1 VCPKG_BINARY_SOURCES=clear LC_ALL=C TZ=UTC
checkout() {
  local dir=$1 url=$2 revision=$3
  git init -q "$dir"
  git -C "$dir" fetch --depth=1 "$url" "$revision"
  git -C "$dir" checkout --detach FETCH_HEAD
  test "$(git -C "$dir" rev-parse HEAD)" = "$revision"
}
checkout "$work/sdk" https://github.com/meganz/sdk.git "$sdk_sha"
checkout "$work/vcpkg" https://github.com/microsoft/vcpkg.git "$vcpkg_sha"
python3 -I "$here/patch-mega-apple.py" "$work/sdk" > "$work/sdk-platform-patch.log"
phase=icu-host-prerequisites
# The pinned ICU overlay and vcpkg-make/libsodium require these Homebrew
# packages. The latter explicitly accepts either libtoolize or glibtoolize.
# Resolve only missing supported host tools; no SDK or dependency pin changes.
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1
missing=()
for package in autoconf automake autoconf-archive libtool; do
  if [[ -z "$(brew list --versions "$package" 2>/dev/null || true)" ]];then missing+=("$package");fi
done
if [[ ${#missing[@]} != 0 ]];then brew install "${missing[@]}" > "$work/icu-host-install.log" 2>&1;fi
# Homebrew installs GNU libtool with a g prefix on macOS; do not prepend
# libexec/gnubin or shadow Apple's libtool, which creates the target archives.
gnu_libtool="$(brew --prefix libtool)"
archive_aclocal="$(brew --prefix autoconf-archive)/share/aclocal"
export PATH="$gnu_libtool/bin:$PATH"
export LIBTOOLIZE="$gnu_libtool/bin/glibtoolize"
export ACLOCAL_PATH="$archive_aclocal:$gnu_libtool/share/aclocal${ACLOCAL_PATH:+:$ACLOCAL_PATH}"
test -x "$LIBTOOLIZE"
test -x "$gnu_libtool/bin/glibtool"
test -r "$gnu_libtool/share/aclocal/libtool.m4"
test -r "$gnu_libtool/share/aclocal/ltdl.m4"
test -r "$gnu_libtool/include/ltdl.h"
test -r "$gnu_libtool/lib/libltdl.dylib" || test -r "$gnu_libtool/lib/libltdl.a"
{ brew list --versions autoconf automake autoconf-archive libtool; command -v autoreconf; command -v automake; command -v glibtoolize; autoreconf --version | head -1; automake --version | head -1; "$LIBTOOLIZE" --version | head -1; /usr/bin/make --version | head -1; perl -MIPC::Cmd -e 'print "Perl IPC::Cmd available\n"'; } > "$work/icu-host-tools.log" 2>&1
# ICU 74.2 configure.ac requires AX_CHECK_COMPILE_FLAG, not just autoreconf.
# Confirm the installed formula and the default autoreconf/aclocal lookup
# using an owned host compiler probe before starting the expensive SDK build.
archive_macro="$archive_aclocal/ax_check_compile_flag.m4"
test -r "$archive_macro"
mkdir "$work/icu-host-probe"
cat > "$work/icu-host-probe/configure.ac" <<'HOST_PROBE'
AC_INIT([ocf-icu-host-prerequisites],[1])
AC_PROG_CC
m4_ifndef([AX_CHECK_COMPILE_FLAG], [AC_MSG_ERROR(['autoconf-archive' is missing])])
AX_CHECK_COMPILE_FLAG([-Wall], [], [AC_MSG_ERROR([host compiler flag check failed])])
AC_OUTPUT
HOST_PROBE
(cd "$work/icu-host-probe"; autoreconf -fi; ./configure) > "$work/icu-host-probe.log" 2>&1
phase=libtool-host-prerequisites
# Reproduce the exact pinned helper's macro discovery, including both libtool
# and ltdl diagnostics. aclocal can return success even when it prints them.
mkdir "$work/vcpkg-aclocal-host-probe"
cp "$work/vcpkg/ports/vcpkg-make/configure.ac" "$work/vcpkg-aclocal-host-probe/configure.ac"
(cd "$work/vcpkg-aclocal-host-probe"; aclocal --dry-run) > "$work/libtool-host-aclocal.log" 2>&1
if grep -Eq 'System package .* is missing\.' "$work/libtool-host-aclocal.log"; then
  echo "Pinned vcpkg host macro discovery failed; see libtool-host-aclocal.log" >&2
  false
fi
# Host-only, credential-free probe. Link the formula's ltdl with the host
# compiler and use GNU libtool to compile a real static convenience library.
# Do not export host include/link flags into the Apple target SDK build.
mkdir "$work/libtool-host-probe"
cat > "$work/libtool-host-probe/configure.ac" <<'HOST_PROBE'
AC_INIT([ocf-libtool-host-prerequisites],[1])
AM_INIT_AUTOMAKE([foreign])
AC_PROG_CC
LT_INIT([disable-shared])
AC_CHECK_HEADERS([ltdl.h], [], [AC_MSG_ERROR([host ltdl.h missing])])
AC_CHECK_LIB([ltdl], [lt_dlinit], [], [AC_MSG_ERROR([host libltdl missing])])
AC_CONFIG_FILES([Makefile])
AC_OUTPUT
HOST_PROBE
cat > "$work/libtool-host-probe/Makefile.am" <<'HOST_PROBE'
noinst_LTLIBRARIES = libocfhost.la
libocfhost_la_SOURCES = library.c
check_PROGRAMS = witness
witness_SOURCES = witness.c
witness_LDADD = libocfhost.la
TESTS = witness
HOST_PROBE
printf '%s\n' 'int ocf_host_witness(void) { return 42; }' > "$work/libtool-host-probe/library.c"
cat > "$work/libtool-host-probe/witness.c" <<'HOST_PROBE'
#include <ltdl.h>
int ocf_host_witness(void);
int main(void) {
    if (ocf_host_witness() != 42 || lt_dlinit() != 0) return 1;
    return lt_dlexit() != 0;
}
HOST_PROBE
(cd "$work/libtool-host-probe";
 autoreconf -fi;
 CPPFLAGS="-I$gnu_libtool/include" LDFLAGS="-L$gnu_libtool/lib" ./configure;
 /usr/bin/make check) > "$work/libtool-host-probe.log" 2>&1
phase=bootstrap
"$work/vcpkg/bootstrap-vcpkg.sh" -disableMetrics > "$work/bootstrap.log" 2>&1
mkdir "$work/aggregates" "$work/notices" "$work/headers"
cp "$root/native/audio_sources/apple/include/SourceTransport.h" "$work/headers/"
cat > "$work/headers/module.modulemap" <<'MODULE'
module OCFAppleSourceTransport {
  header "SourceTransport.h"
  export *
}
MODULE
for spec in "${targets[@]}"; do
  platform=${spec%:*}; arch=${spec#*:}; key="$platform-$arch"
  case "$spec" in
    iphoneos:arm64) triplet=arm64-ios-mega; system=iOS; min=15.0; expected=IOS;;
    iphonesimulator:arm64) triplet=arm64-ios-simulator-mega;system=iOS;min=15.0;expected=IOSSIMULATOR;;
    iphonesimulator:x86_64) triplet=x64-ios-simulator-ocf;system=iOS;min=15.0;expected=IOSSIMULATOR;;
    macosx:arm64) triplet=arm64-osx-mega;system=Darwin;min=12.0;expected=MACOS;;
    macosx:x86_64) triplet=x64-osx-mega;system=Darwin;min=12.0;expected=MACOS;;
    *) exit 2;;
  esac
  phase="$key-swift-store-typecheck"
  case "$platform" in
    iphoneos) swift_target="$arch-apple-ios$min";;
    iphonesimulator) swift_target="$arch-apple-ios$min-simulator";;
    macosx) swift_target="$arch-apple-macosx$min";;
  esac
  xcrun --sdk "$platform" swiftc -typecheck -swift-version 5 -target "$swift_target" -sdk "$(xcrun --sdk "$platform" --show-sdk-path)" "$root/native/audio_sources/apple/AppleSourceBookmarkStore.swift" > "$work/$key-swift-store.log" 2>&1
  build="$work/build-$key";installed="$work/installed-$key"; phase="$key-dependency-plan"
  export VCPKG_ROOT="$work/vcpkg"
  overlay=(--overlay-ports="$work/sdk/cmake/vcpkg_overlay_ports")
  if [[ "$system" == iOS ]]; then overlay=(--overlay-ports="$work/sdk/cmake/vcpkg_overlay_ports/ios_overlays" "${overlay[@]}");fi
  "$work/vcpkg/vcpkg" install --dry-run --x-manifest-root="$work/sdk" --x-install-root="$installed" --triplet="$triplet" --host-triplet="$host_triplet" "${overlay[@]}" --overlay-triplets="$here/triplets" --overlay-triplets="$work/sdk/cmake/vcpkg_overlay_triplets" --x-feature=use-openssl > "$work/$key-dryrun.log" 2>&1
  phase="$key-configure"
  cmake -S "$here" -B "$build" -G 'Unix Makefiles' \
    -DOCF_ROOT="$root" -DSDK_ROOT="$work/sdk" -DVCPKG_ROOT="$work/vcpkg" \
    -DCMAKE_TOOLCHAIN_FILE="$work/vcpkg/scripts/buildsystems/vcpkg.cmake" \
    -DVCPKG_TARGET_TRIPLET="$triplet" -DVCPKG_HOST_TRIPLET="$host_triplet" \
    -DVCPKG_INSTALLED_DIR="$installed" -DVCPKG_OSX_SYSROOT="$platform" \
    -DCMAKE_SYSTEM_NAME="$system" -DCMAKE_OSX_SYSROOT="$platform" \
    -DCMAKE_OSX_ARCHITECTURES="$arch" -DCMAKE_OSX_DEPLOYMENT_TARGET="$min" \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY -DCMAKE_EXPORT_COMPILE_COMMANDS=ON -DCMAKE_MAKE_PROGRAM=/usr/bin/make \
    > "$work/$key-configure.log" 2>&1
  # Reject host/system ICU selection before compiling. Only target-installed
  # public vcpkg headers and static ICU libraries may satisfy the SDK.
  python3 -I - "$build/compile_commands.json" "$installed/$triplet" "$work/sdk/src/utils.cpp" <<'PYICU'
from pathlib import Path
import json,shlex,sys
commands=json.loads(Path(sys.argv[1]).read_text());owned=Path(sys.argv[2]).resolve();source=Path(sys.argv[3]).resolve()
rows=[r for r in commands if Path(r['file']).resolve()==source]
assert len(rows)==1,'Expected exact SDK ICU consumer compilation'
args=shlex.split(rows[0]['command']);paths=[]
for i,a in enumerate(args):
    if a in ('-I','-isystem') and i+1<len(args):paths.append(Path(args[i+1]).resolve())
    elif a.startswith('-I') and len(a)>2:paths.append(Path(a[2:]).resolve())
    elif a.startswith('-isystem') and len(a)>len('-isystem'):paths.append(Path(a[len('-isystem'):]).resolve())
assert any(p.is_relative_to(owned) and (p/'unicode/coll.h').is_file() for p in paths),'ICU public target headers absent from actual compiler input'
for name in ('libicui18n.a','libicuuc.a','libicudata.a'):
    library=(owned/'lib'/name).resolve()
    assert library.is_relative_to(owned) and library.is_file(),'ICU target static archive missing or foreign'
PYICU
  phase="$key-compile"
  cmake --build "$build" --target ocf_apple_source_link_probe --parallel 4 > "$work/$key-build.log" 2>&1
  phase="$key-link-path"
  probe=$(python3 -I "$here/resolve-link-probe.py" "$build" "$platform" 2> "$work/$key-link-path.log")
  phase="$key-link-architecture"
  xcrun lipo -archs "$probe" > "$work/$key-architectures.log" 2>&1
  test "$(cat "$work/$key-architectures.log")" = "$arch"
  phase="$key-link-platform"
  xcrun vtool -show-build "$probe" > "$work/$key-load.log" 2>&1
  grep -Ei "platform[[:space:]]+$expected([[:space:]]|$)" "$work/$key-load.log"
  ! grep -Ei 'building for.+but linking|building for.+object file built for|ignoring file.+building for' "$work/$key-build.log"
  phase="$key-link-symbols"
  xcrun nm -gU "$probe" > "$work/$key-symbols.log" 2>&1
  grep -F 'OBJC_CLASS_$_OCFSourceTransport' "$work/$key-symbols.log"
  phase="$key-link-libraries"
  xcrun otool -L "$probe" > "$work/$key-libraries.log" 2>&1
  python3 -I - "$work/$key-libraries.log" <<'PY'
from pathlib import Path
import sys
for line in Path(sys.argv[1]).read_text().splitlines()[1:]:
    lib=line.strip().split(' (compatibility version')[0]
    assert lib.startswith(('/usr/lib/','/System/Library/Frameworks/')), 'Unexpected dynamic/non-public SDK dependency'
PY
  phase="$key-link-collector"
  python3 -I "$here/collect-link-inputs.py" "$build/CMakeFiles/ocf_apple_source_link_probe.dir/link.txt" "$build" "$work" "$work/$key-archives.txt" "$work/$key-system-flags.txt" > "$work/$key-link-collector.log" 2>&1
  archives=();while IFS= read -r file; do archives+=("$file");done < "$work/$key-archives.txt"
  # Static aggregate from actual linked dependencies, not arbitrary LIB_DIR.
  aggregate="$work/aggregates/libocf-$key.a"
  xcrun libtool -static -o "$aggregate" "${archives[@]}" > "$work/$key-aggregate.log" 2>&1
  test -s "$aggregate" && test "$(xcrun lipo -archs "$aggregate")" = "$arch"
  phase="$key-notices"
  python3 -I - "$installed/$triplet" "$work/notices/$key" "$root" "$work/$key-archives.txt" "$work/$key-system-flags.txt" "$aggregate" "$work/$key-receipt.json" "$spec" <<'PY'
import pathlib,sys,json,hashlib,shlex,re
installed,notes,root,archive_list,flags,aggregate,receipt=map(pathlib.Path,sys.argv[1:8])
spec=sys.argv[8]
notes.mkdir()
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
archives=[pathlib.Path(p) for p in archive_list.read_text().splitlines()]
assert {'libicui18n.a','libicuuc.a','libicudata.a'}<={p.name for p in archives},'Public ICU target libs missing from actual probe link'
system=shlex.split(flags.read_text())
frameworks={'Foundation','CoreFoundation','Security','SystemConfiguration','AudioToolbox','UIKit','CoreGraphics','CoreImage','ImageIO','AVFoundation','QuickLookThumbnailing','UniformTypeIdentifiers','Cocoa','CoreServices','DiskArbitration'}
for i,v in enumerate(system):
    if v=='-framework':assert system[i+1] in frameworks
    elif v.startswith('-l'):assert v[2:] in {'c++','System','m','z','iconv','resolv','bz2','xml2','compression','sqlite3','dl'}
    else:assert i>0 and system[i-1]=='-framework' and v in frameworks
# All target-installed dependency notices are exact vcpkg output, including
# public ICU. Internal SDK source dependencies have the pinned Android copies.
for p in sorted((installed/'share').glob('*/copyright')):
    (notes/(p.parent.name+'.txt')).write_bytes(p.read_bytes())
assert any(p.name.startswith('icu') for p in notes.iterdir()),'Actual public ICU dependency notice absent'
internal=root/'android/audio-sources/notice-assets/third-party/mega-dependencies'
for name in ('ccronexpr','csv','http_parser','utf8proc','zxcvbn-c'):
    p=internal/(name+'.txt');assert p.is_file();(notes/('sdk-'+name+'.txt')).write_bytes(p.read_bytes())
receipt.write_text(json.dumps({'slice':spec,'static_aggregate_sha256':sha(aggregate),'archives':[{'name':p.name,'sha256':sha(p)} for p in archives],'system_link_flags':system,'public_icu_notice':True,'notice_files':{p.name:sha(p) for p in notes.iterdir()}},indent=2,sort_keys=True)+'\n')
PY
done
phase=xcframework
args=()
for platform in iphoneos iphonesimulator macosx; do
  slices=()
  for spec in "${targets[@]}"; do if [[ "${spec%:*}" == "$platform" ]]; then slices+=("$work/aggregates/libocf-$platform-${spec#*:}.a");fi;done
  [[ ${#slices[@]} -gt 0 ]] || continue
  path="$work/aggregates/libOCFAppleSourceTransport-$platform.a"
  if [[ ${#slices[@]} == 1 ]]; then cp "${slices[0]}" "$path"; else xcrun lipo -create "${slices[@]}" -output "$path";fi
  args+=(-library "$path" -headers "$work/headers")
done
mkdir "$work/stage"
xcodebuild -create-xcframework "${args[@]}" -output "$work/stage/OCFAppleSourceTransport.xcframework" > "$work/xcframework.log" 2>&1
phase=receipt
python3 -I - "$work" "$sdk_sha" "$vcpkg_sha" <<'PY'
import hashlib,json,pathlib,sys
w=pathlib.Path(sys.argv[1]);sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
receipts=[json.loads(p.read_bytes()) for p in sorted(w.glob('*-receipt.json'))]
root=w/'stage/OCFAppleSourceTransport.xcframework';notes=w/'notices'
result={'sdk_revision':sys.argv[2],'vcpkg_revision':sys.argv[3],'websocket_upload':False,'public_static_icu':True,'slices':{r['slice']:r for r in receipts},'xcframework_files':{str(p.relative_to(root)):sha(p) for p in root.rglob('*') if p.is_file()},'notice_files':{str(p.relative_to(notes)):sha(p) for p in notes.rglob('*') if p.is_file()}}
(w/'stage/receipt.json').write_text(json.dumps(result,indent=2,sort_keys=True)+'\n')
print(json.dumps(result))
PY
mv "$work/notices" "$notices"
mv "$work/stage" "$stage"
