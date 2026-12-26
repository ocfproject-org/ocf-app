#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Existing upload signer only. Never copy a signed AAB or key into an artifact.
set +x
set -euo pipefail
umask 077
[[ $# == 2 ]]
stage=$(realpath -e -- "$1")
cert=$2
[[ $cert =~ ^[0-9a-f]{64}$ && "$cert" == "${GOOGLE_PLAY_UPLOAD_CERT_SHA256:-}" ]]
[[ "${GOOGLE_PLAY_KEYSTORE_TYPE:-}" == PKCS12 ]]
[[ "${GOOGLE_PLAY_UPLOAD_KEY_ALIAS:-}" == ocf-play-upload ]]
: "${GOOGLE_PLAY_UPLOAD_KEYSTORE_BASE64:?Missing existing upload keystore}"
: "${GOOGLE_PLAY_UPLOAD_STORE_PASSWORD:?Missing existing store password}"
mapfile -t inputs < <(find "$stage" -maxdepth 1 -type f -name '*_unsigned.aab')
[[ ${#inputs[@]} == 1 ]]
scratch=$(mktemp -d "$RUNNER_TEMP/ocf-play-sign.XXXXXXXX")
trap 'rm -rf -- "$scratch"' EXIT
key="$scratch/upload.keystore"
python3 - "$key" <<'PY'
import base64, os, sys
from pathlib import Path
raw = base64.b64decode(os.environ["GOOGLE_PLAY_UPLOAD_KEYSTORE_BASE64"], validate=True)
if not 0 < len(raw) <= 32768:
    raise SystemExit("Unexpected upload keystore size")
with Path(sys.argv[1]).open("xb") as out:
    out.write(raw)
PY
unset GOOGLE_PLAY_UPLOAD_KEYSTORE_BASE64
signed="$stage/signed.aab"
[[ ! -e "$signed" ]]
# Suppress keytool/jarsigner output. Passwords are environment arguments, never values in argv.
jarsigner -keystore "$key" -storetype "$GOOGLE_PLAY_KEYSTORE_TYPE" \
  -storepass:env GOOGLE_PLAY_UPLOAD_STORE_PASSWORD \
  -digestalg SHA-256 -sigfile OCFPLAY -signedjar "$signed" "${inputs[0]}" "$GOOGLE_PLAY_UPLOAD_KEY_ALIAS" \
  > "$scratch/sign-log" 2>&1 || { echo 'Historical Play upload signing failed.' >&2; exit 1; }
unset GOOGLE_PLAY_UPLOAD_STORE_PASSWORD
rm -f -- "$key" "$scratch/sign-log"
java packaging/play/VerifyPlayJar.java "$signed" "$cert"
