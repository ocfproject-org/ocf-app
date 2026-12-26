#!/usr/bin/env python3
"""Read-only Apple API checks using the already provisioned Developer upload key."""
import base64
import datetime as dt
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

HOST = "https://api.appstoreconnect.apple.com"
BUNDLE = "org.ocfproject.ocf"
VERSION = "0.1.0"
BUILD = "285"


def require(value, message):
    if not value:
        raise ValueError(message)


def b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=")


def der_to_jose(data):
    # P-256 ECDSA signatures are always short form DER length (<128).
    require(len(data) >= 8 and data[0] == 0x30 and data[1] == len(data)-2, "Invalid signature")
    values = []
    offset = 2
    for _ in range(2):
        require(offset + 2 < len(data) and data[offset] == 2, "Invalid signature integer")
        size = data[offset+1]
        offset += 2
        value = data[offset:offset+size]
        require(len(value) == size and 1 <= size <= 33 and value[0] < 128, "Invalid signature integer")
        if len(value) > 32:
            require(value[0] == 0, "Oversized signature integer")
            value = value[1:]
        values.append(value.rjust(32, b"\0"))
        offset += size
    require(offset == len(data), "Trailing signature bytes")
    return b"".join(values)


def scope_entry(path, params=None):
    # Apple scope matching considers the actual query, dropping only the three
    # documented pagination/sort parameters. Use the literal bracketed syntax
    # from Apple's JWT scope documentation, with the same request fields and filters.
    require(re.fullmatch(r"/v1/(?:apps|builds|apps/[0-9]+/(?:betaGroups|buildUploads|relationships/buildUploads)|buildUploads/[A-Za-z0-9-]{1,128})", path),
            "Unexpected read-only API path")
    scoped = {k: v for k, v in (params or {}).items() if k not in ("limit", "cursor", "sort")}
    query = urllib.parse.urlencode(scoped, safe="[],")
    return "GET " + path + ("?" + query if query else "")


def token(key, path, params=None):
    kid, issuer = (os.environ[n] for n in ("OCF_APPLE_API_KEY_ID", "OCF_APPLE_API_ISSUER"))
    require(re.fullmatch(r"[A-Z0-9]{10}", kid) and re.fullmatch(r"[0-9A-Fa-f-]{36}", issuer), "Key metadata invalid")
    encode = lambda obj: b64(json.dumps(obj, separators=(",", ":")).encode())
    now = int(time.time())
    body = encode({"alg": "ES256", "kid": kid, "typ": "JWT"}) + b"." + encode({"iss": issuer, "iat": now, "exp": now+300, "aud": "appstoreconnect-v1", "scope": [scope_entry(path, params)]})
    signature = subprocess.run(["openssl", "dgst", "-sha256", "-sign", str(key)], input=body,
                               stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=True).stdout
    return (body + b"." + b64(der_to_jose(signature))).decode()


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise ValueError("Unexpected API redirect")


class ScopeMismatch(ValueError):
    """The specifically documented Apple scope rejection, not a missing record."""


def exact_scope_error(status, obj):
    errors = obj.get("errors", []) if isinstance(obj, dict) else []
    return status == 403 and isinstance(errors, list) and bool(errors) and all(
        isinstance(item, dict) and str(item.get("status")) == "403" and
        item.get("code") == "FORBIDDEN.REQUEST_DOES_NOT_MATCH_SCOPE" for item in errors)


def get_document(key, path, params=None):
    url = HOST + path + ("?" + urllib.parse.urlencode(params) if params else "")
    request = urllib.request.Request(url, headers={"Authorization": "Bearer " + token(key, path, params), "Accept": "application/json"}, method="GET")
    try:
        with urllib.request.build_opener(NoRedirect).open(request, timeout=25) as response:
            data = json.load(response)
    except urllib.error.HTTPError as error:
        try:
            # Never print a remote body, identifier, URL or any credential.
            problem = json.loads(error.read(65536))
        except (ValueError, OSError):
            problem = None
        if exact_scope_error(error.code, problem):
            raise ScopeMismatch("Apple rejected exact GET scope; upload existence remains unknown") from None
        raise ValueError("Apple API access or request failed") from None
    require(isinstance(data, dict), "Malformed API data")
    return data


def get(key, path, params=None):
    data = get_document(key, path, params)
    require(isinstance(data.get("data"), list) and not data.get("links", {}).get("next"), "Incomplete API data; review required")
    total = data.get("meta", {}).get("paging", {}).get("total")
    require(total is None or (type(total) is int and total == len(data["data"])), "Incomplete API total; review required")
    return data["data"]


def app_id(key):
    apps = get(key, "/v1/apps", {"filter[bundleId]": BUNDLE, "fields[apps]": "bundleId", "limit": "2"})
    require(len(apps) == 1 and apps[0].get("attributes", {}).get("bundleId") == BUNDLE, "Exact app unavailable")
    value = apps[0]["id"]
    require(re.fullmatch(r"[0-9]+", value), "Invalid app ID")
    return value


def check_groups(groups):
    for group in groups:
        attrs = group.get("attributes", {})
        require(attrs.get("hasAccessToAllBuilds") is False, "Automatic assignment or unknown tester scope; no upload")
        require(attrs.get("publicLinkEnabled") is not True, "Existing public tester link requires a separate review")


def check_unused(builds):
    for build in builds:
        version = build.get("attributes", {}).get("version")
        require(isinstance(version, str) and re.fullmatch(r"[1-9][0-9]*", version), "Unrecognized existing build number")
        require(int(version) < int(BUILD), "Build number is not unused and higher than current iOS build")


def check_pending_uploads(uploads):
    for item in uploads:
        attrs = item.get("attributes", {})
        require(attrs.get("platform") == "IOS", "Unexpected upload platform")
        version = attrs.get("cfBundleShortVersionString")
        number = attrs.get("cfBundleVersion")
        require(isinstance(version, str) and isinstance(number, str), "Incomplete upload history")
        if version == VERSION:
            require(re.fullmatch(r"[1-9][0-9]*", number) and int(number) < int(BUILD),
                    "Existing or pending upload uses an equal or higher build number")


def verify_owner_observation(env, now):
    # This is a factual observation obtained by the owner in their own ASC UI,
    # not an alternate generic upload enablement or an inference from HTTP403.
    source = "7a03636a35942230899973713f9f9b57202d04ad"
    control = env.get("OCF_APPROVED_WORKFLOW_SHA", "")
    require(re.fullmatch(r"[0-9a-f]{40}", control) and env.get("GITHUB_SHA") == control,
            "Owner observation not tied to current approved workflow")
    require(env.get("OCF_REVIEWED_SHA") == source and env.get("OCF_APPLE_VERSION") == VERSION
            and env.get("OCF_APPLE_BUILD_NUMBER") == BUILD, "Owner observation candidate changed")
    expected = f"IOS|{VERSION}|{BUILD}|{source}|{control}|ALL_STATUSES_CLEAR|NO_COMPETING_UPLOADER"
    require(env.get("OCF_OWNER_UPLOAD_OBSERVATION") == expected,
            "Missing exact owner All Statuses observation and no competing uploader")
    stamp = env.get("OCF_OWNER_UPLOAD_OBSERVED_AT_UTC", "")
    require(re.fullmatch(r"[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z", stamp),
            "Invalid owner observation UTC")
    observed = dt.datetime.strptime(stamp, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=dt.timezone.utc)
    age = now - observed
    require(dt.timedelta(0) <= age <= dt.timedelta(minutes=30),
            "Owner upload history observation is stale or future dated")


def query_pending_uploads(key, app, env, now, *, read_list=get, read_one=get_document):
    # The collection remains the primary authority; when it succeeds, manual
    # observation cannot override any existing pending/reserved collision.
    fields = "cfBundleShortVersionString,cfBundleVersion,platform"
    try:
        uploads = read_list(key, f"/v1/apps/{app}/buildUploads", {
            "filter[platform]": "IOS", "fields[buildUploads]": fields, "limit": "100"})
    except ScopeMismatch:
        # Independent documented relationship read. Never infer empty from the
        # scope error and never silently ignore missing details for a known ID.
        try:
            links = read_list(key, f"/v1/apps/{app}/relationships/buildUploads", {"limit": "200"})
        except ScopeMismatch:
            verify_owner_observation(env, now())
            print("PENDING_UPLOAD_HISTORY_OWNER_UI_OBSERVATION (both documented API scopes rejected; not automated absence)")
            return
        uploads = []
        seen = set()
        for item in links:
            uid = item.get("id", "")
            require(item.get("type") == "buildUploads" and re.fullmatch(r"[A-Za-z0-9-]{1,128}", uid) and uid not in seen,
                    "Unexpected build upload relationship")
            seen.add(uid)
            data = read_one(key, f"/v1/buildUploads/{uid}", {"fields[buildUploads]": fields}).get("data", {})
            require(data.get("type") == "buildUploads" and data.get("id") == uid,
                    "Incomplete pending upload details")
            platform = data.get("attributes", {}).get("platform")
            require(platform in ("IOS", "MAC_OS", "TV_OS", "VISION_OS"), "Unexpected upload platform")
            if platform == "IOS":
                uploads.append(data)
    check_pending_uploads(uploads)
    print("PENDING_UPLOAD_HISTORY_API_VERIFIED")


def query_builds(key, app, exact=False):
    params = {"filter[app]": app, "filter[preReleaseVersion.version]": VERSION,
              "filter[preReleaseVersion.platform]": "IOS", "fields[builds]": "version,processingState,buildAudienceType,expired", "limit": "200"}
    if exact:
        params["filter[version]"] = BUILD
    return get(key, "/v1/builds", params)


def main():
    key = Path(sys.argv[1]); operation = sys.argv[2]
    app = app_id(key)
    if operation == "preflight":
        check_groups(get(key, f"/v1/apps/{app}/betaGroups", {"fields[betaGroups]": "hasAccessToAllBuilds,publicLinkEnabled,isInternalGroup", "limit": "200"}))
        check_unused(query_builds(key, app))
        # Include reserved or processing uploads not yet present in /v1/builds.
        query_pending_uploads(key, app, os.environ, lambda: dt.datetime.now(dt.timezone.utc))
        print("Exact iOS version, build history and no automatic/public assignment verified (read-only).")
    elif operation == "audience":
        # After upload, only confirm the exact Apple-issued audience. No writes.
        deadline = time.monotonic() + 300
        while time.monotonic() < deadline:
            matches = query_builds(key, app, True)
            require(len(matches) <= 1, "Ambiguous processed build")
            if matches:
                attrs = matches[0]["attributes"]
                require(attrs.get("version") == BUILD and attrs.get("expired") is False, "Unexpected build metadata")
                audience = attrs.get("buildAudienceType")
                require(audience in (None, "INTERNAL_ONLY"), "Apple did not mark internal-only; do not assign testers")
                state = attrs.get("processingState")
                require(state not in ("FAILED", "INVALID"), "Apple processing rejected build")
                if audience == "INTERNAL_ONLY" and state == "VALID":
                    print("APPLE_INTERNAL_ONLY_VALID; no testers assigned; installation unverified")
                    return
            time.sleep(15)
        raise ValueError("Processing/audience not confirmed; do not retry upload or assign testers")
    else:
        raise ValueError("Unexpected operation")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, OSError, TypeError, subprocess.CalledProcessError):
        # No remote body, user, token, credentials, private key path or app metadata in public logs.
        sys.exit("Apple read-only preflight/audience verification incomplete. Check protected account state before any retry or tester assignment.")
