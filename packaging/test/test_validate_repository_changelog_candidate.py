# SPDX-License-Identifier: Apache-2.0
import importlib
import sys
import unittest
from pathlib import Path

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
admit=importlib.import_module("validate-repository-changelog-candidate")


class AdmissionTests(unittest.TestCase):
    def release(self):
        v="v0.1.0-alpha.353";root="https://github.com/ocfproject-org/ocf-app/releases"
        p="ocf-preview_0.1.0-alpha.353_"
        names=["OCF-ANDROID-PREVIEW-UPDATE.json","OCF-ANDROID-UPDATE.json",
               "SHA256SUMS.txt","SHA256SUMS-linux.txt","SHA256SUMS-windows.txt"]
        for suffix in ("android_arm64.apk","android_x64.apk","linux_amd64.deb",
                       "windows-x64.zip","windows-x64-setup.exe"):
            names.append(p+suffix)
            if suffix.endswith((".apk",".exe")):names.append(p+suffix+".sha256")
        return {"html_url":root+"/tag/"+v,"assets":[
            {"name":n,"state":"uploaded","size":1,"digest":"sha256:"+"a"*64,
             "browser_download_url":root+"/download/"+v+"/"+n} for n in names]}

    def test_complete_assets_and_aliases(self):
        r=self.release()
        admit.validate_assets(r,"v0.1.0-alpha.353")
        r["assets"][0]["digest"]="sha256:"+"b"*64
        with self.assertRaisesRegex(ValueError,"aliases"):
            admit.validate_assets(r,"v0.1.0-alpha.353")

    def test_missing_or_wrong_origin_assets(self):
        r=self.release();r["assets"].pop()
        with self.assertRaisesRegex(ValueError,"complete ordinary"):
            admit.validate_assets(r,"v0.1.0-alpha.353")
        r=self.release();r["assets"][0]["browser_download_url"]="https://example.invalid/file"
        with self.assertRaisesRegex(ValueError,"Invalid public asset"):
            admit.validate_assets(r,"v0.1.0-alpha.353")

    def test_chapter_preserves_unreleased_and_history(self):
        old="# App\n\n## Unreleased\n\n- Existing note\n\n## 0.1.0-alpha.351 — public prerelease\n\n- Old note\n"
        current=old.replace("## 0.1.0-alpha.351","## 0.1.0-alpha.353 — public prerelease\n\n- Real new note\n\n## 0.1.0-alpha.351")
        admit.validate_chapters(old,current,current,"v0.1.0-alpha.353",1)
        for changed in (current.replace("Old note","Rewritten"),current.replace("Real new note","Made up"),current.replace("Existing note","Lost")):
            with self.assertRaisesRegex(ValueError,"exact additive"):
                admit.validate_chapters(old,changed,current,"v0.1.0-alpha.353",1)
        with self.assertRaisesRegex(ValueError,"exact additive"):
            admit.validate_chapters(old,old,current,"v0.1.0-alpha.353",1)
