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
case "${1:-}" in
  provision)
    proof_gate
    mac_store_provision
    ;;
  build)
    proof_gate
    mac_store_build
    ;;
  cleanup)
    mac_store_cleanup
    ;;
  *) die 'Signed-only proof accepts provision, build or cleanup only.' ;;
esac
