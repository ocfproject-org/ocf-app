# SPDX-License-Identifier: Apache-2.0
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "retry-gradle-maven-429.sh"
MAVEN = ("Could not GET 'https://repo.maven.apache.org/maven2/org/test/a.pom'. "
         "Received status code 429 from server: Too Many Requests")


@unittest.skipUnless(os.name == "posix", "Bash runner fixture")
class GradleMavenRetryTest(unittest.TestCase):
    def run_fixture(self, message, success, format="aab"):
        with TemporaryDirectory() as name:
            root = Path(name)
            sleep = root / "sleep"
            sleep.write_text("#!/bin/sh\nprintf '%s\\n' \"$1\" >> \"$DELAYS\"\nexit 0\n")
            sleep.chmod(0o700)
            gradle = root / "gradle"
            gradle.write_text(
                "#!/bin/sh\nprintf 'attempt\\n' >> \"$RECEIPT\"\n"
                "if [ \"$(wc -l < \"$RECEIPT\")\" -ge \"$SUCCESS\" ]; "
                "then exit 0; fi\nprintf '%s\\n' \"$MESSAGE\"; exit 23\n"
            )
            gradle.chmod(0o700)
            receipt = root / "attempts"
            env = dict(os.environ, PATH=f"{root}:{os.environ['PATH']}",
                       RUNNER_TEMP=name, RECEIPT=str(receipt),
                       SUCCESS=str(success), MESSAGE=message, DELAYS=str(root / "delays"),
                       FORMAT=format)
            result = subprocess.run(["bash", str(SCRIPT), str(gradle)],
                                    env=env, capture_output=True, text=True)
            self.assertEqual(list(root.glob("ocf-gradle-429.*")), [])
            delays = root / "delays"
            observed = [int(v) for v in delays.read_text().splitlines()] if delays.exists() else []
            self.assertEqual(observed, ([75,165,255] if format in ("aab","preview-x64") else [60,150,240])[:len(receipt.read_text().splitlines())-1])
            return result.returncode, len(receipt.read_text().splitlines())

    def test_observed_throttle_and_exhaustion(self):
        self.assertEqual(self.run_fixture(MAVEN, 2), (0, 2))
        self.assertEqual(self.run_fixture(MAVEN, 5), (23, 4))
        self.assertEqual(self.run_fixture(MAVEN, 4, "apk"), (0, 4))
        self.assertEqual(self.run_fixture(MAVEN, 5, "preview-x64"), (23, 4))

    def test_preview_plugin_portal_redirect_to_maven_central(self):
        preview = (
            "Could not get resource 'https://plugins.gradle.org/m2/org/jetbrains/kotlin/"
            "kotlin-gradle-plugins-bom/2.2.20/kotlin-gradle-plugins-bom-2.2.20.pom'.\n"
            "Could not GET 'https://repo.maven.apache.org/maven2/org/jetbrains/kotlin/"
            "kotlin-gradle-plugins-bom/2.2.20/kotlin-gradle-plugins-bom-2.2.20.pom'. "
            "Received status code 429 from server: Too Many Requests"
        )
        self.assertEqual(self.run_fixture(preview, 2), (0, 2))
        self.assertEqual(self.run_fixture(preview.replace("429", "500"), 2), (23, 1))

    def test_integrity_unrecognized_repository_and_other_failures_are_terminal(self):
        for message in ("NDK 27.1.12297006: Error on ZipFile unknown archive",
                        MAVEN + "\nDependency verification failed: hash mismatch",
                        MAVEN.replace("repo.maven.apache.org", "elsewhere.example"),
                        MAVEN.replace("429", "403"),
                        "Compilation failed"):
            with self.subTest(message=message):
                self.assertEqual(self.run_fixture(message, 3), (23, 1))
        self.assertEqual(self.run_fixture("", 1), (0, 1))
