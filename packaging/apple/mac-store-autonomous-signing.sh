#!/usr/bin/env bash
# Dedicated exact Mac upload. Existing standard and proof-only entrypoints unchanged.
set +x
set -euo pipefail
source packaging/apple/mac-app-store-signing-core.sh
upload_gate() {
  python3 "$control/packaging/apple/mac-store-autonomous-upload.py" reserved
  python3 "$control/packaging/apple/release.py" config
}
# Diagnose the exact original predicate without emitting private certificate data.
proof_signature_diagnostic() {
  python3 "$control/packaging/apple/mac-app-store-proof-diagnostic.py" "$root" "$1"
}
# Apple documents WWDR G3 as the issuer for Mac Installer Distribution.
# Supply that public intermediate only to the ephemeral keychain; never add
# root certificates, trust overrides, or change any system trust settings.
proof_installer_chain() {
  local chain="$root/installer-chain"
  mkdir "$chain"
  curl --fail --location --proto '=https' --tlsv1.2 --silent --show-error \
    https://www.apple.com/certificateauthority/AppleWWDRCAG3.cer -o "$chain/g3.cer"
  curl --fail --location --proto '=https' --tlsv1.2 --silent --show-error \
    https://www.apple.com/appleca/AppleIncRootCertificate.cer -o "$chain/root.cer"
  [[ "$(shasum -a 256 "$chain/g3.cer" | cut -d ' ' -f1)" == dcf21878c77f4198e4b4614f03d696d89c66c66008d4244e1b99161aac91601f ]] || die 'Apple public intermediate digest differs.'
  [[ "$(shasum -a 256 "$chain/root.cer" | cut -d ' ' -f1)" == b0b1730ecbc7ff4505142c49f1295e6eda6bcaed7e2c68c5be91b5a11001f024 ]] || die 'Apple public root digest differs.'
  openssl x509 -inform DER -in "$chain/g3.cer" -out "$chain/g3.pem"
  openssl x509 -inform DER -in "$chain/root.cer" -out "$chain/root.pem"
  # Apple-specific critical installer OID is not implemented by generic
  # OpenSSL. Permit its supplemental signature/date check only after exact
  # DER validation of every critical extension (no unknown extensions).
  # Native macOS pkgutil still requires an exact positive status and exact identity/hash.
  openssl x509 -in "$root/installer-cert.pem" -outform DER -out "$chain/leaf.cer"
  python3 "$control/packaging/apple/mac-installer-leaf-extensions.py" "$chain/leaf.cer"
  openssl verify -ignore_critical -CAfile "$chain/root.pem" -untrusted "$chain/g3.pem" "$root/installer-cert.pem" > "$chain/leaf-chain.log" 2>&1 || die 'Installer leaf signature or validity fails against the pinned Apple G3 chain.'
  # A duplicate certificate may already exist in the imported identity;
  # tolerate import failure only if readback contains the exact pinned DER.
  security import "$chain/g3.cer" -k "$keychain" -t cert -f x509 > "$chain/import.log" 2>&1 || :
  security find-certificate -a -c 'Apple Worldwide Developer Relations Certification Authority' -p "$keychain" > "$chain/readback.pem" 2> "$chain/readback.log" || die 'Cannot read back Apple intermediate from private keychain.'
  python3 - "$chain/readback.pem" <<'CHAIN'
import hashlib, re, ssl, sys
from pathlib import Path
certs = re.findall(r'-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----', Path(sys.argv[1]).read_text(), re.S)
assert any(hashlib.sha256(ssl.PEM_cert_to_DER_cert(c)).hexdigest() == 'dcf21878c77f4198e4b4614f03d696d89c66c66008d4244e1b99161aac91601f' for c in certs), 'Pinned public intermediate missing from temporary keychain'
CHAIN
  printf 'MAC_INSTALLER_LEAF_CHAIN_VERIFIED_G3_INTERMEDIATE_READBACK\n'
}
proof_installer_preflight() {
  local installer fixture
  installer=$(sed -n '2p' "$root/verified-identities")
  fixture="$root/installer-preflight"
  mkdir -p "$fixture/payload"
  printf 'OCF credential-free synthetic installer preflight\n' > "$fixture/payload/proof.txt"
  pkgbuild --root "$fixture/payload" --identifier org.ocfproject.ocf.proof-fixture \
    --version 1 "$fixture/component.pkg" > "$fixture/component.log" 2>&1 || die 'Synthetic component packaging failed.'
  productbuild --package "$fixture/component.pkg" --sign "$installer" --keychain "$keychain" \
    "$fixture/signed.pkg" > "$fixture/productbuild.log" 2>&1 || die 'Synthetic installer signing failed.'
  pkgutil --check-signature "$fixture/signed.pkg" > "$fixture/signature.log" 2>&1 || {
    proof_signature_diagnostic preflight || :
    die 'Synthetic installer pkgutil verification failed.'
  }
  python3 "$control/packaging/apple/mac-store-proof-native-verifier.py" package-signature "$fixture/signature.log" "$installer" "$(cat "$root/installer-cert-sha256")" || {
    proof_signature_diagnostic preflight || :
    die 'Synthetic installer signature predicate failed before native archive.'
  }
  printf 'MAC_INSTALLER_CERTIFICATE_PREFLIGHT_PASSED\n'
}
control=$(pwd)
# Control-side parser applies the same exact native status and fingerprint
# check to the synthetic and final package, while the product source stays
# pinned to the already reviewed release.
helper="$control/packaging/apple/mac-store-proof-native-verifier.py"
case "${1:-}" in
  provision)
    upload_gate
    mac_store_provision
    ;;
  build)
    upload_gate
    proof_installer_chain
    proof_installer_preflight
    trap 'rc=$?; if (( rc != 0 )) && [[ -f "$root/package-signature.log" ]]; then proof_signature_diagnostic final || :; fi; exit "$rc"' EXIT
    mac_store_build
    trap - EXIT
    ;;
  upload)
    upload_gate
    [[ -s "$root/verified.pkg" && -s "$root/verified.sha256" &&
       "$(shasum -a 256 "$root/verified.pkg" | cut -d ' ' -f1)" == "$(cat "$root/verified.sha256")" ]] ||
       die 'No exact verified package.'
    [[ "${OCF_APPLE_API_KEY_ID:-}" =~ ^[A-Z0-9]{10}$ &&
       "${OCF_APPLE_API_ISSUER:-}" =~ ^[A-Fa-f0-9]{8}(-[A-Fa-f0-9]{4}){3}-[A-Fa-f0-9]{12}$ &&
       "${OCF_APPLE_API_P8:-}" == *'BEGIN PRIVATE KEY'* ]] || die 'Missing Developer-role upload key.'
    keydir="$HOME/.appstoreconnect/private_keys"
    [[ ! -L "$HOME/.appstoreconnect" && ! -L "$keydir" ]] || die 'Unexpected upload key directory.'
    mkdir -p "$keydir"
    key="$keydir/AuthKey_$OCF_APPLE_API_KEY_ID.p8"
    [[ ! -e "$key" && ! -L "$key" ]] || die 'Upload key path occupied.'
    trap 'rm -f -- "$key"' EXIT
    printf '%s\n' "$OCF_APPLE_API_P8" > "$key"
    unset OCF_APPLE_API_P8
    # Provider preflight is repeated just before using the package and just
    # after the nonmutating validation. No forbidden/unknown history fallback.
    python3 "$control/packaging/apple/mac-store-autonomous-asc.py" "$key" preflight
    xcrun altool --validate-app --type macos -f "$root/verified.pkg" \
      --apiKey "$OCF_APPLE_API_KEY_ID" --apiIssuer "$OCF_APPLE_API_ISSUER" > "$root/apple-validation.log" 2>&1 ||
      die 'Apple package validation not confirmed. No upload attempted.'
    python3 "$control/packaging/apple/mac-store-autonomous-asc.py" "$key" preflight
    python3 "$control/packaging/apple/mac-store-autonomous-upload.py" reserved
    [[ "$(shasum -a 256 "$root/verified.pkg" | cut -d ' ' -f1)" == "$(cat "$root/verified.sha256")" ]] ||
      die 'Verified package changed.'
    xcrun altool --upload-app --type macos -f "$root/verified.pkg" \
      --apiKey "$OCF_APPLE_API_KEY_ID" --apiIssuer "$OCF_APPLE_API_ISSUER" > "$root/apple-upload.log" 2>&1 ||
      die 'Upload outcome unknown; immutable reservation consumed, do not retry.'
    printf 'MAC_OS_BUILD_295_UPLOAD_COMMAND_ACCEPTED; provider processing and installation unverified\n'
    python3 "$control/packaging/apple/mac-store-autonomous-asc.py" "$key" audience
    ;;
  cleanup)
    mac_store_cleanup
    ;;
  *) die 'Expected provision, build, upload or cleanup.' ;;
esac
