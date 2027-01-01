# SPDX-License-Identifier: Apache-2.0
import hashlib
from pathlib import Path
import sys
import tempfile
import unittest
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from desktop_promotion import missing_assets, ownership_marker
from publish_verified_windows_setup import digest, require_public_zip, require_same_run_artifact, stage


class WindowsSetupPromotionTest(unittest.TestCase):
    version = "0.1.0-alpha.245"
    source = "1" * 40
    zip_hash = "2" * 64
    basename = f"ocf-preview_{version}_windows-x64"
    name = basename + "-setup.exe"

    def fixture(self, root, exe=b"MZtest", note=None, extra=False):
        path = root / "candidate.zip"
        note = note if note is not None else (
            f"{hashlib.sha256(exe).hexdigest()}  {self.name}\r\n".encode())
        with ZipFile(path, "w") as archive:
            archive.writestr(self.name, exe)
            archive.writestr(self.name + ".sha256", note)
            if extra:
                archive.writestr(self.basename + ".zip", b"unapproved")
        return path

    def test_setup_update_mutex_is_cooperative_and_installation_is_per_user(self):
        iss = (Path(__file__).resolve().parents[1] / "windows" / "preview.iss").read_text()
        fields = {key: value for key, value in
                  (line.split("=", 1) for line in iss.splitlines() if "=" in line)}
        self.assertEqual(fields["AppMutex"], r"Local\OCFProject.OCF.Windows.User.Update")
        self.assertEqual(fields["SetupMutex"], r"Local\OCFProject.OCF.Windows.User.SetupActive")
        self.assertEqual(fields["CloseApplications"], "no")
        self.assertEqual(fields["RestartApplications"], "no")
        self.assertEqual(fields["PrivilegesRequired"], "lowest")

    def test_workflow_requires_standard_account_candidate_before_append(self):
        workflow = (Path(__file__).resolve().parents[2] / ".github/workflows/app-release-candidates.yml").read_text()
        setup = workflow.split("\n  windows-setup:", 1)[1].split("\n  publish-desktop:", 1)[0]
        desktop = workflow.split("\n  publish-desktop:", 1)[1].split("\n  publish-windows-setup:", 1)[0]
        append = workflow.split("\n  publish-windows-setup:", 1)[1]
        self.assertIn("needs: [plan, freeze-plan, windows, verify-desktop]", setup)
        self.assertIn("contents: read", setup)
        self.assertNotIn("contents: write", setup)
        self.assertIn("test-windows-setup-standard-host.ps1", setup)
        self.assertIn("ocf-windows-setup-x64-", setup)
        self.assertIn("needs: [plan, freeze-plan, verify-desktop, windows-setup]", desktop)
        self.assertIn("needs.verify-desktop.outputs.linux-qualified == '1' || (needs.verify-desktop.outputs.windows-qualified == '1' && needs.windows-setup.result == 'success')", desktop)
        self.assertIn('[[ "$WINDOWS_QUALIFIED" == 1 && "$SETUP_RESULT" == success ]]',desktop)
        self.assertIn('--platform windows --setup-artifact-id "$SETUP_ID" --setup-artifact-digest "$SETUP_DIGEST" --setup-zip-sha256 "$SETUP_ZIP_SHA"',desktop)
        self.assertIn('--platform linux',desktop)
        self.assertIn("Extract exact already-runtime-tested guided Setup", setup)
        self.assertIn("--guided-setup-dir", setup)
        self.assertIn("needs: [plan, freeze-plan, publish-desktop, windows-setup]", append)
        self.assertIn("github.ref == 'refs/heads/main'", append)
        self.assertIn("needs.windows-setup.result == 'success'", append)
        self.assertIn("publish_verified_windows_setup.py", append)
        self.assertIn('--zip-sha256 "$ZIP_SHA"', append)
        self.assertNotIn("gh release create", append)

    def test_stage_exact_pair(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            archive = self.fixture(root)
            result = stage(archive, digest(archive), self.version, root)
            self.assertEqual(result[self.name], digest(root / self.name))
            self.assertEqual(result[self.name + ".sha256"], digest(root / (self.name + ".sha256")))

    def test_stage_rejects_corruption_wrong_name_extra_file_and_non_exe(self):
        for kwargs, reason in (
            ({"note": b"0" * 64 + f"  {self.name}\n".encode()}, "checksum mismatch"),
            ({"note": b"0" * 64 + b"  replacement.exe\n"}, "checksum sidecar"),
            ({"extra": True}, "artifact entries"),
            ({"exe": b"Not PE"}, "Windows executable"),
        ):
            with self.subTest(reason=reason), tempfile.TemporaryDirectory() as tmp:
                root = Path(tmp)
                path = self.fixture(root, **kwargs)
                with self.assertRaisesRegex(ValueError, reason):
                    stage(path, digest(path), self.version, root)

    def test_stage_rejects_wrong_artifact_digest_before_extracting(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            archive = self.fixture(root)
            with self.assertRaisesRegex(ValueError, "artifact digest"):
                stage(archive, "sha256:" + "0" * 64, self.version, root)
            self.assertFalse((root / self.name).exists())

    def test_same_run_retry_accepts_only_verified_prior_attempt(self):
        env = {"GITHUB_RUN_ID": "610", "GITHUB_RUN_ATTEMPT": "3"}
        expected = "sha256:" + "b" * 64
        name = f"ocf-windows-setup-x64-{self.source}-610-"
        row = {"name": name + "1", "expired": False, "digest": expected,
               "workflow_run": {"id": 610, "head_sha": self.source}, "size_in_bytes": 500}
        require_same_run_artifact(row, env, self.source, expected)
        require_same_run_artifact(dict(row, name=name + "3"), env, self.source, expected)
        for change in (
            {"name": name + "4"}, {"name": name + "0"}, {"name": name + "03"},
            {"name": name.replace("-610-", "-.610-") + "2"},
            {"name": name.replace(self.source, "4" * 40) + "2"},
            {"digest": "sha256:" + "a" * 64},
            {"workflow_run": {"id": 611, "head_sha": self.source}},
            {"workflow_run": {"id": 610, "head_sha": "4" * 40}},
            {"workflow_run": {"id": 610}},
        ):
            with self.subTest(change=change), self.assertRaisesRegex(ValueError, "same-run"):
                require_same_run_artifact(dict(row, **change), env, self.source, expected)

    def test_requires_public_exact_windows_zip(self):
        matching = {"name": self.basename + ".zip", "digest": "sha256:" + self.zip_hash,
                    "state": "uploaded"}
        ok = {"draft": False, "published_at": "2026-12-21", "assets": [matching]}
        require_public_zip(ok, self.version, self.zip_hash)
        for changes in ({"draft": True}, {"assets": []}, {"assets": [matching, matching]},
                        {"assets": [dict(matching, digest="sha256:" + "a" * 64)]}):
            with self.subTest(changes=changes), self.assertRaisesRegex(ValueError, "not on the public release"):
                require_public_zip(dict(ok, **changes), self.version, self.zip_hash)

    def test_refuses_collision_and_is_idempotent(self):
        expected = {self.name: "sha256:" + "a" * 64}
        release = {"tag_name": "v" + self.version, "prerelease": True,
                   "body": ownership_marker(self.source), "assets": []}
        self.assertEqual(missing_assets(release, release["tag_name"], self.source, expected),
                         [self.name])
        release["assets"].append({"name": self.name, "state": "uploaded", "digest": expected[self.name]})
        self.assertEqual(missing_assets(release, release["tag_name"], self.source, expected), [])
        release["assets"][0]["digest"] = "sha256:" + "b" * 64
        with self.assertRaisesRegex(ValueError, "Refusing to replace"):
            missing_assets(release, release["tag_name"], self.source, expected)


if __name__ == "__main__":
    unittest.main()
