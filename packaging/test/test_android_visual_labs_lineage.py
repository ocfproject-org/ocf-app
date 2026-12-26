# SPDX-License-Identifier: Apache-2.0
import sys
import tempfile
from pathlib import Path
from zipfile import ZipFile
import unittest


sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from check_android_visual_labs_engine import REQUIRED_EXPORTS, verify_symbols
from check_android_visual_labs_lineage import (  # noqa: E402
    AdmissionError, CERT_SHA, NEXT_VERSION, NEXT_CODE, check_identity,
    assert_signer, check_same_payload, payload_digests,
)


def badging(package='org.ocfproject.ocf.labs', code=NEXT_CODE, version=NEXT_VERSION, label='OCF Labs'):
    return f"package: name='{package}' versionCode='{code}' versionName='{version}' targetSdkVersion='36'\napplication-label:'{label}'\n"


def signer(cert=CERT_SHA, v3='true', count=1):
    return f'Number of signers: {count}\nVerified using v2 scheme (APK Signature Scheme v2): true\nVerified using v3 scheme (APK Signature Scheme v3): {v3}\nSigner #1 certificate SHA-256 digest: {cert}\n'


class PrivateLabsLineageTest(unittest.TestCase):
    def test_package_and_version(self):
        check_identity(badging(), NEXT_CODE, NEXT_VERSION)
        for invalid in (badging(package='org.ocfproject.ocf.preview'), badging(package='org.ocfproject.ocf'), badging(code=5009), badging(version='0.1.0-labs.9'), badging(label='OCF Preview')):
            with self.assertRaises(AdmissionError):
                check_identity(invalid, NEXT_CODE, NEXT_VERSION)

    def test_only_historical_signer_and_schemes(self):
        assert_signer(signer())
        for invalid in (signer(cert='0'*64), signer(v3='false'), signer(count=2), signer()+f'Signer #2 certificate SHA-256 digest: {CERT_SHA}\n'):
            with self.assertRaises(AdmissionError):
                assert_signer(invalid)

    def test_engine_export_gate_rejects_stale_or_undefined_symbols(self):
        def symbols(exports):
            return "\n".join(f"00000100 T {name}" for name in sorted(exports))
        verify_symbols(symbols(REQUIRED_EXPORTS))
        for missing in REQUIRED_EXPORTS:
            with self.subTest(missing=missing), self.assertRaises(ValueError):
                verify_symbols(symbols(REQUIRED_EXPORTS - {missing}) + f"\n         U {missing}")
        with self.assertRaises(ValueError):
            verify_symbols(symbols({"ocf_labs_visual_enable", "ocf_labs_visual_read",
                                    "ocf_labs_analysis_enable", "ocf_labs_analysis_spectrum"}))

    def test_exact_payload_not_zip_metadata(self):
        with tempfile.TemporaryDirectory() as tmp:
            a,b = Path(tmp)/'a.apk',Path(tmp)/'b.apk'
            def write(path, data):
                with ZipFile(path, 'w') as z:
                    for key, value in data.items():
                        z.writestr(key,value)
            write(a, {'AndroidManifest.xml': b'one','classes.dex':b'two'})
            write(b, {'classes.dex':b'two','AndroidManifest.xml':b'one'})
            check_same_payload(a,b)
            write(b, {'AndroidManifest.xml':b'changed','classes.dex':b'two'})
            with self.assertRaises(AdmissionError): check_same_payload(a,b)
            write(b, {'AndroidManifest.xml':b'one','classes.dex':b'two','extra':b'x'})
            with self.assertRaises(AdmissionError): check_same_payload(a,b)
            write(b, {'AndroidManifest.xml':b'one','META-INF/test.RSA': b'v1'})
            with self.assertRaises(AdmissionError): payload_digests(b)

if __name__ == '__main__': unittest.main()
