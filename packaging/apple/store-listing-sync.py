#!/usr/bin/env python3
"""Fill only the existing initial OCF Apple listing drafts. No submission or build operations."""
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request

P = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("existing_asc", P / "internal-qa-asc.py")
asc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(asc)
APP = "6852250373"
BUNDLE = "org.ocfproject.ocf"
INFO = "d8705a1f-8f6c-483d-acf5-a1704fe4ce1b"
VERSIONS = {"IOS": "d15f2f35-dd26-4f8f-ab2e-c90f3a7b1547", "MAC_OS": "c0c67c58-9d6d-451e-9568-c0e4a0aa4377"}
EN_IDS = {INFO: "5bdcfa13-0fa6-4fde-9abb-58116355740f", VERSIONS["IOS"]: "ce9908ce-eb57-40c8-be4c-4b1b2bf50755", VERSIONS["MAC_OS"]: "31be71d0-ffc4-498b-b162-2e39ada9091c"}
LOCALES = {"en-US", "es-ES", "pt-BR", "fr-FR", "zh-Hans"}
URLS = {"marketingUrl": "https://ocfproject.org/", "supportUrl": "https://ocfproject.org/apple-support/", "privacyPolicyUrl": "https://ocfproject.org/apple-privacy/"}
TYPES = {"appInfoLocalizations": ("appInfo", "appInfos", {"name", "subtitle", "privacyPolicyUrl"}),
         "appStoreVersionLocalizations": ("appStoreVersion", "appStoreVersions", {"description", "keywords", "promotionalText", "marketingUrl", "supportUrl"})}
MANIFEST = P.parents[1] / "docs/store-listings/apple-initial-draft.json"
UUID = r"[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}"


def require(value, message):
    if not value:
        raise ValueError(message)


def load_manifest(path=MANIFEST):
    doc = json.loads(path.read_text(encoding="utf-8"))
    require(set(doc) == {"schema", "purpose", "app_id", "bundle_id", "app_info_id", "versions", "draft_version", "locales", *URLS}, "Unexpected listing manifest fields")
    require(doc["schema"] == 1 and doc["purpose"] == "draft metadata only; publication requires separate exact product gates" and doc["app_id"] == APP and doc["bundle_id"] == BUNDLE and doc["app_info_id"] == INFO and doc["versions"] == VERSIONS and doc["draft_version"] == "1.0", "Wrong exact initial draft")
    require(all(doc[k] == v for k, v in URLS.items()) and set(doc["locales"]) == LOCALES, "Unexpected listing URL or locale")
    for row in doc["locales"].values():
        bounds = {"name": 30, "subtitle": 30, "promotionalText": 170, "description": 4000, "keywords": 100}
        require(set(row) == set(bounds) and row["name"] == "Open Consciousness Functions", "Unexpected copy field or app name")
        require(all(isinstance(row[k], str) and 0 < len(row[k]) <= n for k, n in bounds.items()), "Listing field exceeds limit")
        require(len(row["keywords"].encode("utf-8")) <= 100, "Keywords exceed byte limit")
    return doc


def allowed(method, path, payload):
    fixed = {f"/v1/apps/{APP}", f"/v1/apps/{APP}/appInfos", f"/v1/apps/{APP}/appStoreVersions",
             f"/v1/appInfos/{INFO}/appInfoLocalizations", *(f"/v1/appStoreVersions/{i}/appStoreVersionLocalizations" for i in VERSIONS.values())}
    if method == "GET":
        require(path in fixed and payload is None, "Unapproved API read")
        return
    require(method in {"POST", "PATCH"} and isinstance(payload, dict) and set(payload) == {"data"}, "Unapproved API write")
    data = payload["data"]
    kind = data.get("type")
    require(kind in TYPES and isinstance(data.get("attributes"), dict), "Unapproved metadata type")
    rel, parent_type, fields = TYPES[kind]
    if method == "POST":
        require(path == f"/v1/{kind}" and set(data) == {"type", "attributes", "relationships"}, "Unapproved create")
        require(set(data["attributes"]) == fields | {"locale"} and data["attributes"]["locale"] in LOCALES, "Unexpected create fields")
        parents = {INFO} if kind == "appInfoLocalizations" else set(VERSIONS.values())
        r = data["relationships"]
        require(set(r) == {rel} and set(r[rel]) == {"data"} and set(r[rel]["data"]) == {"type", "id"} and r[rel]["data"]["type"] == parent_type and r[rel]["data"]["id"] in parents, "Wrong parent")
    else:
        require(set(data) == {"type", "id", "attributes"} and re.fullmatch(UUID, data["id"]) and path == f"/v1/{kind}/{data['id']}" and 0 < len(data["attributes"]) and set(data["attributes"]) <= fields, "Unapproved patch fields")


def token(key, kid, issuer):
    require(re.fullmatch(r"[A-Z0-9]{10}", kid) and re.fullmatch(UUID, issuer.lower()), "Invalid key metadata")
    encode = lambda obj: asc.b64(json.dumps(obj, separators=(",", ":")).encode())
    now = int(time.time())
    body = encode({"alg": "ES256", "kid": kid, "typ": "JWT"}) + b"." + encode({"iss": issuer, "iat": now, "exp": now + 120, "aud": "appstoreconnect-v1"})
    signature = subprocess.run(["openssl", "dgst", "-sha256", "-sign", str(key)], input=body, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=True).stdout
    return (body + b"." + asc.b64(asc.der_to_jose(signature))).decode()


class Client:
    def __init__(self, key, kid, issuer):
        self.key, self.kid, self.issuer = key, kid, issuer
        self.opener = urllib.request.build_opener(asc.NoRedirect)

    def request(self, method, path, payload=None):
        allowed(method, path, payload)
        url = asc.HOST + path + ("?limit=200" if method == "GET" and not path.endswith(APP) else "")
        data = json.dumps(payload, ensure_ascii=False).encode("utf-8") if payload is not None else None
        request = urllib.request.Request(url, method=method, data=data, headers={"Authorization": "Bearer " + token(self.key, self.kid, self.issuer), "Accept": "application/json", "Content-Type": "application/json"})
        try:
            with self.opener.open(request, timeout=25) as response:
                doc = json.load(response)
        except urllib.error.HTTPError as error:
            # Never log a remote body, token, private key, or personal identifiers.
            raise ValueError(f"Apple metadata API returned HTTP {error.code} ({method}); re-read before retry") from None
        require(isinstance(doc, dict) and "data" in doc and not doc.get("links", {}).get("next"), "Incomplete Apple result")
        return doc["data"]


def row_map(rows, typ):
    require(isinstance(rows, list), "Expected collection")
    result = {}
    for row in rows:
        require(row.get("type") == typ and re.fullmatch(UUID, row.get("id", "")), "Unexpected localization identity")
        lang = row.get("attributes", {}).get("locale")
        require(isinstance(lang, str) and lang not in result, "Unexpected duplicate localization")
        result[lang] = row
    return result


def draft(client):
    app = client.request("GET", f"/v1/apps/{APP}")
    require(app.get("type") == "apps" and app.get("id") == APP and app.get("attributes", {}).get("bundleId") == BUNDLE, "Wrong app")
    infos = client.request("GET", f"/v1/apps/{APP}/appInfos")
    require(isinstance(infos, list) and len([x for x in infos if x.get("id") == INFO]) == 1, "Existing app info missing")
    info = next(x for x in infos if x.get("id") == INFO)
    a = info.get("attributes", {})
    require(info.get("type") == "appInfos" and (a.get("state") or a.get("appStoreState")) == "PREPARE_FOR_SUBMISSION", "App info is no longer editable initial draft")
    versions = client.request("GET", f"/v1/apps/{APP}/appStoreVersions")
    require(isinstance(versions, list), "Incomplete versions")
    for platform, identity in VERSIONS.items():
        rows = [x for x in versions if x.get("attributes", {}).get("platform") == platform]
        require(len(rows) == 1 and rows[0].get("id") == identity and rows[0].get("type") == "appStoreVersions", "Wrong initial platform draft")
        a = rows[0]["attributes"]
        require(a.get("versionString") == "1.0" and (a.get("appVersionState") or a.get("appStoreState")) == "PREPARE_FOR_SUBMISSION", "Version no longer initial editable draft")


def desired(doc, lang, kind):
    r = doc["locales"][lang]
    return {k: (r[k] if k in r else doc[k]) for k in TYPES[kind][2]}


def listing_groups():
    yield INFO, "appInfoLocalizations", f"/v1/appInfos/{INFO}/appInfoLocalizations"
    for vid in VERSIONS.values():
        yield vid, "appStoreVersionLocalizations", f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations"


def plan(client, doc):
    draft(client)
    changes = []
    for parent, kind, path in listing_groups():
        current = row_map(client.request("GET", path), kind)
        require(current.get("en-US", {}).get("id") == EN_IDS[parent], "Existing English localization changed")
        for lang in sorted(LOCALES):
            target = desired(doc, lang, kind)
            if lang not in current:
                rel, ptype, _ = TYPES[kind]
                payload = {"data": {"type": kind, "attributes": {"locale": lang, **target}, "relationships": {rel: {"data": {"type": ptype, "id": parent}}}}}
                changes.append((parent, lang, kind, "POST", f"/v1/{kind}", payload))
            else:
                row = current[lang]
                a = row["attributes"]
                # Never overwrite owner-edited nonempty values. Subsequent exact
                # revisions need an explicitly reviewed previous-value manifest.
                require(all(a.get(k) in (None, "", value) for k, value in target.items()), "Existing nonempty listing differs; leave unchanged for reconciliation")
                delta = {k: value for k, value in target.items() if a.get(k) != value}
                if delta:
                    identity = row["id"]
                    changes.append((parent, lang, kind, "PATCH", f"/v1/{kind}/{identity}", {"data": {"type": kind, "id": identity, "attributes": delta}}))
    return changes


def sync(client, doc, apply=False):
    planned = plan(client, doc)
    if not apply:
        return len(planned)
    # Apple may automatically create a blank counterpart localization after
    # an app-info locale is added. Refresh the exact fixed target plan after
    # each write, allowing POST to become PATCH only within the initially
    # approved logical target set. Never admit a new target, overwrite
    # nonempty owner text, or repeat an uncertain write.
    remaining = {row[:3] for row in planned}
    require(len(remaining) == len(planned), "Duplicate planned listing target")
    while remaining:
        fresh = plan(client, doc)
        targets = {row[:3] for row in fresh}
        require(len(targets) == len(fresh) and targets <= remaining, "Listing changed since preflight")
        remaining = targets
        if not fresh:
            break
        parent, lang, kind, method, path, payload = fresh[0]
        target = (parent, lang, kind)
        allowed(method, path, payload)
        client.request(method, path, payload)
        checked = plan(client, doc)
        checked_targets = {row[:3] for row in checked}
        require(target not in checked_targets, "Metadata write not verified")
        require(checked_targets <= remaining, "Listing changed since preflight")
        remaining = checked_targets
    require(not plan(client, doc), "Listing incomplete")
    return len(planned)


def main():
    require(len(sys.argv) == 2 and sys.argv[1] in {"plan", "apply", "validate"}, "Invalid listing operation")
    doc = load_manifest()
    if sys.argv[1] == "validate":
        print("APPLE_LISTING_MANIFEST_VALIDATED_NO_API")
        return
    env = os.environ
    required = {"GITHUB_REPOSITORY": "ocfproject-org/ocf-app", "GITHUB_REF": "refs/heads/main", "GITHUB_REF_PROTECTED": "true", "GITHUB_EVENT_NAME": "workflow_dispatch", "GITHUB_RUN_ATTEMPT": "1", "GITHUB_WORKFLOW_REF": "ocfproject-org/ocf-app/.github/workflows/apple-store-listings-autonomous.yml@refs/heads/main"}
    require(all(env.get(k) == v for k, v in required.items()) and re.fullmatch(r"[0-9a-f]{40}", env.get("GITHUB_SHA", "")) and env.get("GITHUB_SHA") == env.get("OCF_REVIEWED_LISTING_SHA"), "Unapproved workflow context")
    pem = os.environ.pop("APPLE_LISTING_API_PRIVATE_KEY")
    kid = os.environ.pop("APPLE_LISTING_API_KEY_ID")
    issuer = os.environ.pop("APPLE_LISTING_API_ISSUER_ID")
    require(pem.strip().startswith("-----BEGIN PRIVATE KEY-----") and pem.strip().endswith("-----END PRIVATE KEY-----"), "Expected .p8 PEM")
    with tempfile.TemporaryDirectory(prefix="ocf-listing-key-") as temp:
        key = Path(temp) / "listing.p8"
        with os.fdopen(os.open(key, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "w") as f:
            f.write(pem.strip() + "\n")
        del pem
        count = sync(Client(key, kid, issuer), doc, sys.argv[1] == "apply")
    if sys.argv[1] == "apply":
        print(f"APPLE_INITIAL_DRAFTS_READBACK_VERIFIED: 5 locales, shared app info, iOS and macOS; {count} planned changes; no submission")
    else:
        print(f"APPLE_INITIAL_DRAFTS_PLAN: {count} metadata writes; no changes")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, OSError, subprocess.CalledProcessError) as error:
        # Local ValueErrors are fixed text; OS/key failures are deliberately redacted.
        print(str(error) if type(error) is ValueError else "Listing automation stopped; verify setup", file=sys.stderr)
        sys.exit(1)
