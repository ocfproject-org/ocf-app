#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Official source-pinned read-only Sources build configuration. No upload,
# signing identity, user credentials or remote share access.
set -euo pipefail
root=$(cd "${1:?Supply product root}" && pwd)
sdk_revision=c9b4bb1648595a27a566f0854694332bca58dd78
stage="$root/native/audio_sources/staged-mega-sdk"
test -f "$root/native/audio_sources/Package.swift"
test ! -L "$stage"
if [[ ! -d "$stage" ]]; then
  temp=$(mktemp -d "$root/native/audio_sources/.sdk-stage.XXXXXXXX")
  trap 'rm -rf -- "$temp"' EXIT
  git init -q "$temp"
  # Optional exact local checkout supports isolated offline verification only.
  origin=${OCF_PINNED_MEGA_SDK_CHECKOUT:-https://github.com/meganz/sdk.git}
  git -C "$temp" fetch --depth=1 "$origin" "$sdk_revision"
  git -C "$temp" checkout --detach FETCH_HEAD
  test "$(git -C "$temp" rev-parse HEAD)" = "$sdk_revision"
  python3 -I - "$temp/Package.swift" <<'PY'
import hashlib,pathlib,sys
p=pathlib.Path(sys.argv[1]);raw=p.read_bytes()
assert hashlib.sha256(raw).hexdigest()=="e70ceab209a705476ea7a443379b83f07ec9a2518eb382d4a65f04bd3433d602"
line=b'                .define("MEGA_USE_WSUPLOAD"),\n'
assert raw.count(line)==1
# SDK supported CMake MEGA_USE_WSUPLOAD=OFF; this SPM compile define is the
# equivalent. Keep the official download and all other manifest bytes intact.
patched=raw.replace(line,b'')
assert hashlib.sha256(patched).hexdigest()=="eed66e74ceeaa4ffac1203d597c2dfe1f8ff3a216ef8c17c64d311e0ca6cb40d"
p.write_bytes(patched)
PY
  mv "$temp" "$stage"
  trap - EXIT
fi
test "$(git -C "$stage" rev-parse HEAD)" = "$sdk_revision"
test "$(git -C "$stage" diff --name-only HEAD)" = Package.swift
test -z "$(git -C "$stage" ls-files --others --exclude-standard)"
python3 -I - "$stage" "$sdk_revision" <<'PY'
import pathlib,hashlib,subprocess,sys,re,json
stage=pathlib.Path(sys.argv[1]);revision=sys.argv[2]
original=subprocess.check_output(['git','-C',str(stage),'show','HEAD:Package.swift'])
patched=(stage/'Package.swift').read_bytes()
line=b'                .define("MEGA_USE_WSUPLOAD"),\n'
sha=lambda b:hashlib.sha256(b).hexdigest()
assert sha(original)=="e70ceab209a705476ea7a443379b83f07ec9a2518eb382d4a65f04bd3433d602"
assert original.count(line)==1 and patched==original.replace(line,b'') and sha(patched)=="eed66e74ceeaa4ffac1203d597c2dfe1f8ff3a216ef8c17c64d311e0ca6cb40d"
checks=lambda b:re.findall(rb'checksum: "([0-9a-f]{64})"',b)
assert len(checks(original))==6 and checks(original)==checks(patched)
print(json.dumps({'sdk_revision':revision,'original_manifest_sha256':sha(original),'apple_readonly_manifest_sha256':sha(patched),'websocket_upload':False,'official_binary_checksums':[x.decode() for x in checks(patched)],'changed_tracked_source_fields':['Package.swift:optional_compile_define_only']}))
PY
