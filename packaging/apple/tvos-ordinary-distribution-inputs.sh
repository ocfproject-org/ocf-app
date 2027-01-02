#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Exact reviewed product projection and device input build. No Apple secrets,
# provider folder access, signing or upload. Device inputs are not qualification.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
[[ $# == 3 && ( "$1" == project || "$1" == device || "$1" == qualification ) ]] || exit 2
mode="$1"; source_sha="$2"; out="$3"
[[ "$source_sha" =~ ^[a-f0-9]{40}$ ]]
test "$(git -C "$root" rev-parse HEAD)" = "$source_sha"
test -z "$(git -C "$root" status --porcelain)"
[[ ! -e "$out" ]] || { echo 'Use fresh owned TV inputs directory' >&2; exit 1; }
mkdir -p "$out"; out="$(cd "$out" && pwd)"
case "$out/" in "$root/"*) exit 1;; esac
export PYTHONDONTWRITEBYTECODE=1 GIT_TERMINAL_PROMPT=0
test "$(node --version)" = v16.14.2
for revision in 20f97a09b816f167647a574cba9b3d7e72f18d5f ba04111c766a362b9075165db6119d0afa85c87f e6ab991f6f7e77339f2645d4cd07ebf8e4290fce; do
  if ! git -C "$root" cat-file -e "$revision^{commit}" 2>/dev/null; then
    git -C "$root" fetch --no-tags https://github.com/ocfproject-org/ocf-app.git "$revision"
  fi
  git -C "$root" cat-file -e "$revision^{commit}"
done
flutter="$out/flutter"
git clone -q --depth 1 --branch 3.50.1 https://github.com/flutter/flutter.git "$flutter"
test "$(git -C "$flutter" rev-parse HEAD)" = ae9b586f34a8443573f82ef57c3bf914a908cbf7
"$flutter/bin/dart" --version
python3 "$root/tvos/product/project_guided_native.py" --repo "$root" --output "$out/GuidedNative" --dart "$flutter/bin/cache/dart-sdk/bin/dart" > "$out/projection.json"
python3 "$root/tvos/product/stage_guided_development_payload.py" --payload "$out/GuidedNative" --verify-only
case "$mode" in
  project) ;;
  device) bash "$root/packaging/apple/tvos-sources-proof/build.sh" "$source_sha" "$out/sdk" "$out/GuidedNative" --distribution-device-inputs ;;
  qualification)
    REVIEWED_HEAD="$source_sha" bash "$root/packaging/apple/tvos-guided-native-rehearsal.sh" "$out/GuidedNative" "$out/guided"
    bash "$root/packaging/apple/tvos-sources-proof/build.sh" "$source_sha" "$out/sdk" "$out/GuidedNative"
    ;;
esac
