#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
# This target cannot launch on simulator, PR, developer laptop or no-store lane.
test "${GITHUB_ACTIONS:-}" = true
test "${GITHUB_REPOSITORY:-}" = ocfproject-org/ocf-app
test "${GITHUB_REF:-}" = refs/heads/main
test "${GITHUB_REF_PROTECTED:-}" = true
test "${GITHUB_RUN_ATTEMPT:-}" = 1
test "${OCF_TVOS_SIGNED_CONTEXT:-}" = YES
test -z "${OCF_TVOS_NO_STORE_PROOF:-}"
test "${CONFIGURATION:-}" = Release
test "${ACTION:-}" = install
test "${PLATFORM_NAME:-}" = appletvos
test "${PRODUCT_BUNDLE_IDENTIFIER:-}" = org.ocfproject.ocf
test "${OCF_TVOS_VERSION:-}" = 1.0
test "${CODE_SIGNING_ALLOWED:-}" = YES
test "${CODE_SIGNING_REQUIRED:-}" = YES
test "${CODE_SIGN_STYLE:-}" = Manual
test "${DEVELOPMENT_TEAM:-}" = B4N594FPL6
test "${PROVISIONING_PROFILE_SPECIFIER:-}" = "$OCF_TVOS_PROFILE_UUID"
[[ "$OCF_TVOS_PROFILE_UUID" =~ ^[0-9A-Fa-f-]{36}$ ]] || exit 2
[[ "$OCF_TVOS_BUILD" =~ ^[1-9][0-9]{0,17}$ ]] || exit 2
[[ "$OCF_TVOS_SOURCE_SHA" =~ ^[0-9a-f]{40}$ ]] || exit 2
test "$(/usr/bin/git -C "$SRCROOT" rev-parse HEAD)" = "$OCF_TVOS_SOURCE_SHA"
test -f "$OCF_ENGINE_LIB"
test -f "$OCF_FLAC_LIB"
test -f "$OCF_TVOS_KEYCHAIN"
python3 "$OCF_TVOS_CONTROL_ROOT/packaging/apple/tvos-release-draft/admission.py" admit
# Ordinary product inputs must be present before Xcode compiles or copies resources.
test -s "$OCF_TV_SOURCE_LIB"
test -n "$OCF_TV_SOURCE_SYSTEM_FLAGS"
test "$(basename "$OCF_TV_GUIDED_PAYLOAD")" = GuidedNative
python3 "$SRCROOT/../product/stage_guided_development_payload.py" --payload "$OCF_TV_GUIDED_PAYLOAD" --verify-only
