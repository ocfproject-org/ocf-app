import copy
import importlib.util
import pathlib
import unittest
import uuid

P = pathlib.Path(__file__).resolve().parents[1] / "store-listing-sync.py"
spec = importlib.util.spec_from_file_location("listing", P)
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)


class Fake:
    def __init__(self):
        self.calls = []
        self.writes = []
        self.app = {"id": m.APP, "type": "apps", "attributes": {"bundleId": m.BUNDLE}}
        self.info = [{"id": m.INFO, "type": "appInfos", "attributes": {"state": "PREPARE_FOR_SUBMISSION"}}]
        self.versions = [{"id": identity, "type": "appStoreVersions", "attributes": {"platform": platform, "versionString": "1.0", "appVersionState": "PREPARE_FOR_SUBMISSION"}} for platform, identity in m.VERSIONS.items()]
        self.rows = {}
        for parent, kind, path in m.listing_groups():
            self.rows[path] = [{"id": m.EN_IDS[parent], "type": kind, "attributes": {"locale": "en-US"}}]
        self.rows[f"/v1/appInfos/{m.INFO}/appInfoLocalizations"][0]["attributes"]["name"] = "Open Consciousness Functions"
        self.ignore_writes = False
        self.auto_counterparts = False

    def request(self, method, path, payload=None):
        m.allowed(method, path, payload)
        self.calls.append((method, path))
        if method == "GET":
            data = {f"/v1/apps/{m.APP}": self.app, f"/v1/apps/{m.APP}/appInfos": self.info,
                    f"/v1/apps/{m.APP}/appStoreVersions": self.versions, **self.rows}
            return copy.deepcopy(data[path])
        self.writes.append((method, path, copy.deepcopy(payload)))
        if self.ignore_writes:
            return {}
        data = payload["data"]
        if method == "POST":
            rel, typ, _ = m.TYPES[data["type"]]
            parent = data["relationships"][rel]["data"]["id"]
            self.rows[f"/v1/{typ}/{parent}/{data['type']}"].append({"id": str(uuid.uuid4()), "type": data["type"], "attributes": data["attributes"]})
            if self.auto_counterparts and data["type"] == "appInfoLocalizations":
                for vid in m.VERSIONS.values():
                    self.rows[f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations"].append({"id": str(uuid.uuid4()), "type": "appStoreVersionLocalizations", "attributes": {"locale": data["attributes"]["locale"]}})
        else:
            row = next(r for group in self.rows.values() for r in group if r["id"] == data["id"])
            row["attributes"].update(data["attributes"])
        return {}


class Listing(unittest.TestCase):
    def setUp(self):
        self.doc = m.load_manifest()
        self.fake = Fake()

    def test_plan_never_writes(self):
        self.assertEqual(m.sync(self.fake, self.doc), 15)
        self.assertEqual(self.fake.writes, [])

    def test_fill_three_groups_and_readback_idempotent(self):
        self.assertEqual(m.sync(self.fake, self.doc, True), 15)
        self.assertEqual(len(self.fake.writes), 15)
        self.assertEqual(m.sync(self.fake, self.doc, True), 0)
        self.assertEqual(len(self.fake.writes), 15)
        for parent, kind, path in m.listing_groups():
            self.assertEqual({r["attributes"]["locale"] for r in self.fake.rows[path]}, m.LOCALES)
            for row in self.fake.rows[path]:
                for k, v in m.desired(self.doc, row["attributes"]["locale"], kind).items():
                    self.assertEqual(row["attributes"][k], v)

    def test_provider_created_blank_counterparts_reconcile(self):
        self.fake.auto_counterparts = True
        self.assertEqual(m.sync(self.fake, self.doc, True), 15)
        self.assertEqual(len(self.fake.writes), 15)
        self.assertEqual(sum(method == "POST" for method, _, _ in self.fake.writes), 4)
        self.assertEqual(m.sync(self.fake, self.doc, True), 0)

    def test_owner_edit_stops_before_first_write(self):
        self.fake.rows[f"/v1/appStoreVersions/{m.VERSIONS['MAC_OS']}/appStoreVersionLocalizations"][0]["attributes"]["description"] = "Owner copy"
        with self.assertRaisesRegex(ValueError, "nonempty"):
            m.sync(self.fake, self.doc, True)
        self.assertEqual(self.fake.writes, [])

    def test_status_and_app_identity_fail_closed(self):
        for field, val in (("versionString", "0.1.0"), ("appVersionState", "READY_FOR_SALE")):
            f = Fake()
            f.versions[0]["attributes"][field] = val
            with self.assertRaises(ValueError):
                m.sync(f, self.doc, True)
            self.assertEqual(f.writes, [])
        self.fake.app["attributes"]["bundleId"] = "wrong"
        with self.assertRaises(ValueError):
            m.sync(self.fake, self.doc, True)
        self.assertEqual(self.fake.writes, [])

    def test_write_without_readback_stops(self):
        self.fake.ignore_writes = True
        with self.assertRaisesRegex(ValueError, "not verified"):
            m.sync(self.fake, self.doc, True)
        self.assertEqual(len(self.fake.writes), 1)

    def test_forbidden_surfaces(self):
        for method, path in [("DELETE", "/v1/appStoreVersions/x"), ("POST", "/v1/reviewSubmissions"),
                             ("POST", "/v1/buildUploads"), ("GET", "/v1/apps/123"), ("PATCH", "/v1/apps/6852250373")]:
            with self.assertRaises(ValueError):
                m.allowed(method, path, None)
        i = m.EN_IDS[m.INFO]
        for attrs in [{"name": "unexpected", "privacyChoicesUrl": "https://x"}, {"whatsNew": "not initial"}]:
            with self.assertRaises(ValueError):
                m.allowed("PATCH", f"/v1/appInfoLocalizations/{i}", {"data": {"id": i, "type": "appInfoLocalizations", "attributes": attrs}})

    def test_manifest_malformed_or_extra_locale_rejected(self):
        import json
        import tempfile
        for bad in ({"app_id": "other"}, {"locales": {**self.doc["locales"], "other": {}}}, {"privacyPolicyUrl": "https://example.org"}):
            with tempfile.TemporaryDirectory() as d:
                name = pathlib.Path(d) / "manifest.json"
                name.write_text(json.dumps({**self.doc, **bad}))
                with self.assertRaises(ValueError):
                    m.load_manifest(name)


if __name__ == "__main__":
    unittest.main()
