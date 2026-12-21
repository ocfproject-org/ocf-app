# SPDX-License-Identifier: Apache-2.0
import copy
import hashlib
import io
import json
from pathlib import Path
import tarfile
from tempfile import TemporaryDirectory
import unittest
from xml.sax.saxutils import quoteattr

from audit_locale_surfaces import MANUAL
import check_android_locale_acceptance as check


SOURCE = "f" * 40
APK = "a" * 64


def xml(*labels, package="org.ocfproject.ocf.preview"):
    attrs = [f'content-desc={quoteattr(label)} class="android.widget.Button" '
             f'enabled="true" package="{package}"' for label in labels]
    return "<hierarchy>" + "".join(f"<node {a}/>" for a in attrs) + "</hierarchy>"


def fixture():
    strings = dict(wav="FIXTURE WAV", timeline_es="FIXTURE ES NAME",
                   timeline_pt="FIXTURE PT NAME", help_es="FIXTURE ES HINT",
                   help_pt="FIXTURE PT HINT", about_es_prefix="FIXTURE ES ABOUT",
                   about_pt_prefix="FIXTURE PT ABOUT", start_pt_prefix="FIXTURE START",
                   prep_pt_first_line="FIXTURE PREP", energy_pt_cues="fixture A · fixture B")
    x = strings
    backup = "b" * 64 + "  /sdcard/Download/OCF-backup-2020-01-01_00-00-00.ocfbackup\n"
    data = {
        "source-commit.txt": SOURCE,
        "installed.sha256": APK + "  /data/app/fixture/base.apk\n",
        "baseline-identity.txt": "appId=1\nversionCode=4 minSdk=24\nfirstInstallTime=T\n",
        "upgrade-identity.txt": "appId=1\nversionCode=5 minSdk=24\nfirstInstallTime=T\n",
        "backup-before.sha256": backup, "backup-after.sha256": backup,
        "baseline-library-es.xml": xml(x["wav"]), "upgrade-library-es.xml": xml(x["wav"]),
        "upgrade-settings-es.xml": xml(x["about_es_prefix"]),
        "upgrade-settings-pt.xml": xml(x["about_pt_prefix"]),
        "upgrade-info-pt.xml": xml(x["start_pt_prefix"]),
        "upgrade-browse-pt.xml": xml(x["prep_pt_first_line"], "fixture title\n"+x["energy_pt_cues"]),
        "timeline-es-cold.xml": xml(x["timeline_es"]),
        "timeline-es-survives-pt.xml": xml(x["timeline_es"]),
        "timeline-pt-cold.xml": xml(x["timeline_es"], x["timeline_pt"]),
        "probe-removed.txt": "Probe absent\n",
    }
    for locale, key in (("es", "help_es"), ("pt-BR", "help_pt")):
        values = dict(locale=locale, state="typed", verifiedHint=x[key], editable="true",
                      focused="true", canSetText="true", textMatches="true", hintMatches="true")
        data[f"help-native-{locale}-typed.txt"] = "".join(
            f"INSTRUMENTATION_RESULT: {k}={v}\n" for k, v in values.items()
        ) + "INSTRUMENTATION_CODE: -1\n"
    return data, {k: check.digest_label(v) for k, v in strings.items()}


class ReplayTest(unittest.TestCase):
    def test_full_fixture(self):
        data, policy = fixture()
        check.compare_upgrade(data, SOURCE, APK, 4, 5)
        check.compare_ui(data, policy)
        check.compare_native(data, policy)

    def test_identity_backup_source_and_hash_mismatch(self):
        data, _ = fixture()
        for name, old, new in (
            ("upgrade-identity.txt", "appId=1", "appId=2"),
            ("upgrade-identity.txt", "firstInstallTime=T", "firstInstallTime=R"),
            ("backup-after.sha256", "b" * 64, "e" * 64),
            ("installed.sha256", APK, "d" * 64),
            ("source-commit.txt", SOURCE, "c" * 40),
        ):
            with self.subTest(name=name, new=new):
                changed = dict(data, **{name: data[name].replace(old, new)})
                with self.assertRaises(ValueError):
                    check.compare_upgrade(changed, SOURCE, APK, 4, 5)

    def test_cloud_or_unsigned_probe_cannot_substitute_for_native(self):
        data, policy = fixture()
        key = "help-native-es-typed.txt"
        for text in (data[key].replace("canSetText=true", "canSetText=false"),
                     data[key].replace("INSTRUMENTATION_CODE: -1", "INSTRUMENTATION_CODE: 0"),
                     data[key].replace("state=typed", "state=empty"), "Flutter test passed"):
            with self.subTest(text=text), self.assertRaises(ValueError):
                check.compare_native(dict(data, **{key: text}), policy)

    def test_ordered_cues_and_retained_timeline_titles_are_not_inferred(self):
        data, policy = fixture()
        changed = dict(data, **{"upgrade-browse-pt.xml": data["upgrade-browse-pt.xml"].replace(
            "fixture A · fixture B", "fixture B · fixture A")})
        with self.assertRaises(ValueError):
            check.compare_ui(changed, policy)
        changed = dict(data, **{"timeline-es-survives-pt.xml": xml(
            "FIXTURE ES NAME", package="com.android.settings")})
        with self.assertRaises(ValueError):
            check.compare_ui(changed, policy)

    def test_schedule_covers_every_manual_family_without_clearing_gates(self):
        schedule = json.loads((Path(__file__).parent /
                               "fixtures/android_locale_schedule.json").read_text())
        ids = {"manual::" + name for name in MANUAL}
        check.check_schedule(schedule, ids)
        with self.assertRaises(ValueError):
            check.check_schedule(schedule[:-1], ids)
        changed = copy.deepcopy(schedule)
        changed[0]["mode"] = "passed"
        with self.assertRaises(ValueError):
            check.check_schedule(changed, ids)

    def test_archive_path_and_exact_hash_checks(self):
        data, _ = fixture()
        with TemporaryDirectory() as scratch:
            path = Path(scratch) / "fixture.tar.gz"
            def make(items):
                with tarfile.open(path, "w:gz") as tar:
                    for name, text in items:
                        record = tarfile.TarInfo(name=name)
                        raw = text.encode()
                        record.size = len(raw)
                        tar.addfile(record, io.BytesIO(raw))
                return hashlib.sha256(path.read_bytes()).hexdigest()
            digest = make(data.items())
            self.assertEqual(check.read_archive(path, digest), data)
            with self.assertRaises(ValueError):
                check.read_archive(path, "f" * 64)
            digest = make([*data.items(), ("../prohibited", "not evidence")])
            with self.assertRaises(ValueError):
                check.read_archive(path, digest)
            digest = make([*data.items(), ("installed.sha256", "duplicate")])
            with self.assertRaises(ValueError):
                check.read_archive(path, digest)
