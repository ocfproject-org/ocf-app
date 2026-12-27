#!/usr/bin/env bash
# Narrow signed-only native proof. Never app upload, notarization or delivery.
set +x
set -euo pipefail
source packaging/apple/mac-app-store-signing-core.sh
proof_gate() {
  python3 packaging/apple/mac-app-store-signed-proof-admission.py
  python3 packaging/apple/release.py config
  [[ "${OCF_MAC_SIGNED_PROOF_ENABLED:-}" == true ]] || die 'Signed-only proof is disabled.'
}
# Diagnose the exact original predicate without emitting private certificate data.
proof_signature_diagnostic() {
  python3 "$control/packaging/apple/mac-app-store-proof-diagnostic.py" "$root" "$1"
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
  python3 "$control/packaging/apple/mac-app-store-release.py" package-signature "$fixture/signature.log" "$installer" "$(cat "$root/installer-cert-sha256")" || {
    proof_signature_diagnostic preflight || :
    die 'Synthetic installer signature predicate failed before native archive.'
  }
  printf 'MAC_INSTALLER_CERTIFICATE_PREFLIGHT_PASSED\n'
}
control=$(pwd)
case "${1:-}" in
  provision)
    proof_gate
    mac_store_provision
    ;;
  build)
    proof_gate
    proof_installer_preflight
    # The shared build remains byte-identical to .295. On its failure, an EXIT
    # trap diagnoses the final package if the original verifier reached it.
    trap 'rc=$?; if (( rc != 0 )) && [[ -f "$root/package-signature.log" ]]; then proof_signature_diagnostic final || :; fi; exit "$rc"' EXIT
    mac_store_build
    trap - EXIT
    ;;
  cleanup)
    mac_store_cleanup
    ;;
  *) die 'Signed-only proof accepts provision, build or cleanup only.' ;;
esac
