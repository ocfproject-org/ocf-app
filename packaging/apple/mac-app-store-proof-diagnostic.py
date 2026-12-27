#!/usr/bin/env python3
"""Fixed non-secret predicate diagnostics for the existing Mac installer verifier.

Not an admission check: never treats a failed signature as successful, never
outputs certificate subjects, digests, paths, logs, or other private content.
"""
import importlib.util
from pathlib import Path
import re
import sys

spec = importlib.util.spec_from_file_location('mac_store_release', Path(__file__).with_name('mac-store-proof-native-verifier.py'))
mac = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mac)


def predicates(raw, expected_name, expected_sha256):
    name_re = r'^\s*1\.\s+' + re.escape(expected_name) + r'\s*$'
    first = re.search(r'(?ms)' + name_re + r'(.*?)(?=^\s*[2-9]\.\s|\Z)', raw)
    fingerprint = re.search(r'(?m)^\s*SHA256 Fingerprint:\s*([0-9A-Fa-f :]*(?:\n[ \t]+[0-9A-Fa-f :]+)*)', first[1]) if first else None
    normalized = re.sub(r'[^0-9A-Fa-f]', '', fingerprint[1]) if fingerprint else ''
    result = {
        'expected_digest_shape': re.fullmatch(r'[0-9A-Fa-f]{64}', expected_sha256) is not None,
        'trusted_status': 'Status: signed by a certificate trusted by macOS' in raw,
        'apple_store_developer_status': bool(re.search(r'(?m)^[ \t]*Status:[ \t]*signed by a developer certificate issued by Apple \(Development\)[ \t]*$', raw)),
        'apple_distribution_status': bool(re.search(r'(?m)^[ \t]*Status:[ \t]*signed by a developer certificate issued by Apple for distribution[ \t]*$', raw)),
        'legacy_trusted_status': 'Status: signed by a certificate trusted by Mac OS X' in raw,
        'status_untrusted': bool(re.search(r'(?im)^\s*Status:.*(?:not trusted|untrusted|unknown trust)', raw)),
        'status_expired': bool(re.search(r'(?im)^\s*Status:.*expired', raw)),
        'status_revoked': bool(re.search(r'(?im)^\s*Status:.*revoked', raw)),
        'status_unsigned': bool(re.search(r'(?im)^\s*Status:.*(?:no signature|unsigned)', raw)),
        'expected_leaf_name': re.search(r'(?m)' + name_re, raw) is not None,
        'expected_leaf_type': expected_name.startswith(mac.INSTALLER_PREFIXES),
        'leaf_section': first is not None,
        'leaf_sha256_header_present': bool(first and re.search(r'(?i)SHA\s*[-]?\s*256\s+Fingerprint', first[1])),
        'leaf_sha1_header_present': bool(first and re.search(r'(?i)SHA\s*[-]?\s*1\s+Fingerprint', first[1])),
        'leaf_digest_parsed': fingerprint is not None,
        'leaf_digest_shape': re.fullmatch(r'[0-9A-Fa-f]{64}', normalized) is not None,
        'leaf_digest_matches': bool(fingerprint and normalized.lower() == expected_sha256.lower()),
    }
    try:
        mac.package_signature(raw, expected_name, expected_sha256)
    except ValueError:
        result['original_verifier_pass'] = False
    else:
        result['original_verifier_pass'] = True
    return result


def main():
    if len(sys.argv) != 3 or sys.argv[2] not in ('preflight', 'final'):
        return 2
    try:
        root = Path(sys.argv[1])
        log = root / ('installer-preflight/signature.log' if sys.argv[2] == 'preflight' else 'package-signature.log')
        name = (root / 'verified-identities').read_text().splitlines()[1]
        digest = (root / 'installer-cert-sha256').read_text().strip()
        state = predicates(log.read_text(), name, digest)
    except (OSError, ValueError, IndexError, UnicodeError):
        print('MAC_INSTALLER_DIAGNOSTIC_UNAVAILABLE')
        return 1
    print('MAC_INSTALLER_DIAGNOSTIC', sys.argv[2], ' '.join(f'{key}={int(value)}' for key, value in state.items()))
    return 0


if __name__ == '__main__':
    sys.exit(main())
