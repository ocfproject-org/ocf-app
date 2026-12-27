#!/usr/bin/env bash
# Narrow signed-only native proof. Never app upload, notarization or delivery.
set +x
set -euo pipefail
source packaging/apple/mac-app-store-signing-core-v2.sh
proof_gate() {
  python3 packaging/apple/mac-store-autonomous-proof-v2-admission.py "$RUNNER_TEMP/ocf-apple-public-stage"
  python3 packaging/apple/release.py config
  [[ "${OCF_MAC_SIGNED_PROOF_V2_ENABLED:-}" == true ]] || die 'Fresh signed-only proof is disabled.'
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
    proof_gate
    mac_store_provision
    ;;
  build)
    proof_gate
    proof_installer_chain
    proof_installer_preflight
    # The fresh exact v2 build retains the native signature checks. On failure, an EXIT
    # trap diagnoses the final package if the original verifier reached it.
    trap 'rc=$?; if (( rc != 0 )) && [[ -f "$root/package-signature.log" ]]; then proof_signature_diagnostic final || :; fi; exit "$rc"' EXIT
    mac_store_build
    trap - EXIT
    ;;
  cleanup)
    # Preserve only the local pathname needed for an absence check, never log
    # provisioning identifiers or paths. The shared cleanup removes the root.
    installed=''
    if [[ -f "$root/installed-profile-uuid" ]]; then
      uuid=$(cat "$root/installed-profile-uuid")
      [[ "$uuid" =~ ^[0-9A-Fa-f-]{36}$ ]] || die 'Unexpected cleanup profile reference.'
      installed="$profiles/$uuid.provisionprofile"
    fi
    mac_store_cleanup
    [[ ! -e "$root" && ! -L "$root" && ! -e "$keychain" && ! -L "$keychain" &&
       ( -z "$installed" || ( ! -e "$installed" && ! -L "$installed" ) ) ]] || die 'Private cleanup absence check failed.'
    printf 'MAC_STORE_SIGNED_ONLY_V2_PRIVATE_STATE_CLEANED\n'
    ;;
  *) die 'Signed-only proof accepts provision, build or cleanup only.' ;;
esac
