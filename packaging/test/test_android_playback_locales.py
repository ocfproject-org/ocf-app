# SPDX-License-Identifier: Apache-2.0
import json
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "android/app/src"
DEFAULT = APP / "main/res/values/ocf_playback.xml"
DRAFT = ROOT / "localization/android-playback-draft"


def resources(path):
    items = list(ET.parse(path).getroot())
    values = {item.attrib["name"]: item.text for item in items}
    if len(values) != len(items):
        raise AssertionError("Duplicate playback notification resource")
    return values


class AndroidPlaybackLocales(unittest.TestCase):
    def test_drafts_match_existing_app_actions_without_packaging(self):
        default = resources(DEFAULT)
        self.assertEqual(default, {
            "ocf_playback_channel": "OCF playback",
            "ocf_playback_pause": "Pause",
            "ocf_playback_resume": "Resume",
            "ocf_playback_stop": "Stop",
        })
        self.assertEqual({item.stem for item in DRAFT.glob("*.xml")}, {"es", "pt-BR", "fr", "zh-Hans"})
        for tag, arb in (("es", "es"), ("pt-BR", "pt"), ("fr", "fr"), ("zh-Hans", "zh_Hans")):
            with self.subTest(tag=tag):
                translation = resources(DRAFT / f"{tag}.xml")
                strings = json.loads((ROOT / f"lib/l10n/app_{arb}.arb").read_text())
                self.assertEqual(translation.keys(), default.keys())
                self.assertTrue(translation["ocf_playback_channel"].strip())
                for resource, key in (
                    ("pause", "clipPause"), ("resume", "playerResume"), ("stop", "stop"),
                ):
                    self.assertEqual(translation[f"ocf_playback_{resource}"], strings[key])
        shipped = {
            source for source in APP.glob("*/res/values*/*.xml")
            if any(item.attrib.get("name") in default for item in ET.parse(source).getroot())
        }
        self.assertEqual(shipped, {DEFAULT})

    def test_app_labels_do_not_change_transport_or_metadata(self):
        source = (APP / "main/kotlin/org/ocfproject/ocf/preview/OcfPlaybackService.kt").read_text()
        for snippet in (
            "NotificationChannel(CHANNEL, name, NotificationManager.IMPORTANCE_LOW)",
            "copy.getString(if (isPlaying) R.string.ocf_playback_pause else R.string.ocf_playback_resume)",
            "launchAction(if (isPlaying) PAUSE else PLAY, 1)",
            "copy.getString(R.string.ocf_playback_stop), launchAction(STOP, 2)",
            "val name = copy.getString(R.string.ocf_playback_channel)",
            "val channel = notifications.getNotificationChannel(CHANNEL)",
            "channel.name = name",
            "notifications.createNotificationChannel(channel)",
            "copy: Context = OcfNotificationText.forApp(this)",
            "if (!foreground) return",
            ".notify(NOTIFICATION, notification(nativeState(), copy))",
            ".setContentTitle(title)",
            ".setContentText(subtitle)",
            ".setLargeIcon(cover)",
            ".setVisibility(Notification.VISIBILITY_PUBLIC)",
        ):
            self.assertIn(snippet, source)
