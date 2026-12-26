# SPDX-License-Identifier: Apache-2.0
import base64
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from zipfile import ZipFile

from publisher import Hold, sha_file
import verify_bundle as verify


class DisposableSignerTests(unittest.TestCase):
    def test_actual_jar_signer_and_unsigned_append_rejection(self):
        if not all(shutil.which(program) for program in ("keytool","java","jarsigner")):
            self.fail("Credential-free JDK signing fixture requires keytool/java/jarsigner")
        root=Path(__file__).resolve().parents[2]
        with tempfile.TemporaryDirectory() as temp:
            scratch=Path(temp)
            key=scratch/"fixture.p12"
            passphrase="public-fixture-not-a-secret"
            result=subprocess.run(["keytool","-genkeypair","-storetype","PKCS12","-keystore",str(key),
                "-alias","ocf-play-upload","-storepass",passphrase,"-keypass",passphrase,
                "-keyalg","RSA","-keysize","2048","-validity","2","-dname","CN=OCF TEST ONLY"],
                capture_output=True,check=True)
            cert=subprocess.check_output(["keytool","-exportcert","-keystore",str(key),"-storepass",
                                         passphrase,"-alias","ocf-play-upload"])
            fingerprint=hashlib.sha256(cert).hexdigest()
            stage=scratch/"stage";stage.mkdir()
            unsigned=stage/"synthetic_unsigned.aab"
            with ZipFile(unsigned,"w") as z:
                z.writestr("base/manifest/AndroidManifest.xml","fixture")
                z.writestr("base/assets/flutter_assets/CHANGELOG.md","synthetic fixture")
            env={
                "PATH":os.environ["PATH"],"HOME":str(scratch),"RUNNER_TEMP":str(scratch),
                "GOOGLE_PLAY_UPLOAD_CERT_SHA256":fingerprint,"GOOGLE_PLAY_UPLOAD_KEY_ALIAS":"ocf-play-upload",
                "GOOGLE_PLAY_KEYSTORE_TYPE":"PKCS12",
                "GOOGLE_PLAY_UPLOAD_KEYSTORE_BASE64":base64.b64encode(key.read_bytes()).decode(),
                "GOOGLE_PLAY_UPLOAD_STORE_PASSWORD":passphrase,
            }
            subprocess.run(["bash","packaging/play/sign.sh",str(stage),fingerprint],cwd=root,env=env,check=True,
                           capture_output=True)
            signed=stage/"signed.aab"
            manifest=stage/"synthetic-manifest.xml"
            manifest.write_text('<manifest xmlns:android="http://schemas.android.com/apk/res/android" '
                                'package="org.ocfproject.ocf" android:versionName="0.1.0-alpha.289" '
                                'android:versionCode="289"><uses-sdk android:minSdkVersion="24"/>'
                                '<application android:label="Open Consciousness Functions"/></manifest>')
            expected={"version":"0.1.0-alpha.289","build":289,"unsigned_sha256":sha_file(unsigned)}
            self.assertEqual(verify.verify(unsigned,signed,manifest,expected),sha_file(signed))
            cmd=["java","packaging/play/VerifyPlayJar.java",str(signed),"0"*64]
            self.assertNotEqual(subprocess.run(cmd,cwd=root,capture_output=True).returncode,0)
            with ZipFile(signed,"a") as z:
                z.writestr("base/assets/unsigned-injection.txt","reject")
            self.assertNotEqual(subprocess.run(cmd[:-1]+[fingerprint],cwd=root,capture_output=True).returncode,0)
            with self.assertRaisesRegex(Hold,"payload"):
                verify.verify(unsigned,signed,manifest,expected)


if __name__ == "__main__":
    unittest.main()
