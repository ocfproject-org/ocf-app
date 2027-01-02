#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# No Store admission, no signing, no production version reservation.
set -euo pipefail
test "${OCF_TVOS_NO_STORE_PROOF:-}" = YES
test "${CONFIGURATION:-}" = Release
test "${ACTION:-}" = install
test "${PLATFORM_NAME:-}" = appletvos
test "${PRODUCT_BUNDLE_IDENTIFIER:-}" = org.ocfproject.ocf
test "${CODE_SIGNING_ALLOWED:-}" = NO
test "${CODE_SIGNING_REQUIRED:-}" = NO
test -z "${DEVELOPMENT_TEAM:-}"
test -z "${PROVISIONING_PROFILE_SPECIFIER:-}"
test -z "${CODE_SIGN_IDENTITY:-}"
[[ "${OCF_TVOS_VERSION:-}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Invalid proof source, version, build, or SDK value' >&2; exit 2; }
[[ "${OCF_TVOS_BUILD:-}" =~ ^[1-9][0-9]{0,17}$ ]] || { echo 'Invalid proof source, version, build, or SDK value' >&2; exit 2; }
[[ "${OCF_TVOS_SOURCE_SHA:-}" =~ ^[0-9a-f]{40}$ ]] || { echo 'Invalid proof source, version, build, or SDK value' >&2; exit 2; }
test "$(/usr/bin/git -C "$SRCROOT" rev-parse HEAD)" = "$OCF_TVOS_SOURCE_SHA"
test -f "$OCF_ENGINE_LIB"
test -f "$OCF_FLAC_LIB"
# Ordinary product inputs must be present before Xcode compiles or copies resources.
test -s "$OCF_TV_SOURCE_LIB"
test -n "$OCF_TV_SOURCE_SYSTEM_FLAGS"
test "$(basename "$OCF_TV_GUIDED_PAYLOAD")" = GuidedNative
python3 "$SRCROOT/../product/stage_guided_development_payload.py" --payload "$OCF_TV_GUIDED_PAYLOAD" --verify-only
