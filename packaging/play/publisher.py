#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""OCF's own closed-track Android Publisher client. No retries of mutations."""
from __future__ import annotations

import hashlib
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import re
import sys
import time
from urllib.parse import quote, urlencode
from urllib.request import Request, build_opener, HTTPRedirectHandler
from urllib.error import HTTPError, URLError

PACKAGE = "org.ocfproject.ocf"
# This first policy only supports the existing built-in closed Alpha track.
TRACK = "alpha"
API = "https://androidpublisher.googleapis.com"
SCOPE = "https://www.googleapis.com/auth/androidpublisher"
PUB = "RELEASE_LIFECYCLE_STATE_PUBLISHED"
NOT_SENT = "RELEASE_LIFECYCLE_STATE_NOT_SENT_FOR_REVIEW"
REVIEW = "RELEASE_LIFECYCLE_STATE_IN_REVIEW"
UNSPECIFIED = "RELEASE_LIFECYCLE_STATE_UNSPECIFIED"
DRAFT = "RELEASE_LIFECYCLE_STATE_DRAFT"
APPROVED = "RELEASE_LIFECYCLE_STATE_APPROVED_NOT_PUBLISHED"
REJECTED = "RELEASE_LIFECYCLE_STATE_NOT_APPROVED"
LIFECYCLE_STATES = {PUB, NOT_SENT, REVIEW, UNSPECIFIED, DRAFT, APPROVED, REJECTED}
OBSERVE_DELAYS = (0, 5, 15, 30)  # bounded GET-only observation window
HEX = re.compile(r"[a-f0-9]{64}\Z")
CODE = re.compile(r"[1-9][0-9]{0,8}\Z")
EDIT = re.compile(r"[A-Za-z0-9_-]{1,128}\Z")
MAX_RESPONSE = 8 * 1024 * 1024
MAX_AAB = 256 * 1024 * 1024


class Hold(ValueError):
    """A controlled stop; never transmit provider bodies, tokens or URLs."""


class ProviderHTTP(Hold):
    def __init__(self, operation, status):
        self.status = status
        super().__init__(f"{operation}: HTTP {status}; no automatic mutation retry")


class ProviderTransport(Hold):
    pass


def now_utc():
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def require(condition, message):
    if not condition:
        raise Hold(message)


def decode(raw):
    def pairs(items):
        obj = {}
        for key, val in items:
            require(key not in obj, "Duplicate response JSON key")
            obj[key] = val
        return obj
    return json.loads(raw, object_pairs_hook=pairs)


def canonical(value):
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode()


def sha(value):
    return hashlib.sha256(value).hexdigest()


def stream_digest(handle):
    digest = hashlib.sha256()
    for block in iter(lambda: handle.read(1024 * 1024), b""):
        digest.update(block)
    return digest.hexdigest()


def sha_file(path):
    with path.open("rb") as handle:
        return stream_digest(handle)


def rows(value, key):
    require(isinstance(value, dict), "Unexpected provider response")
    result = value.get(key, [])
    require(isinstance(result, list) and all(isinstance(row, dict) for row in result),
            "Unexpected provider collection")
    return result


def code(value):
    require(type(value) in (str, int) and CODE.fullmatch(str(value)), "Invalid provider versionCode")
    return int(value)


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, status, msg, headers, newurl):
        raise Hold("Unexpected provider redirect; credentials not forwarded")


class Publisher:
    def __init__(self, token):
        require(isinstance(token, str) and 20 <= len(token) <= 5000 and not re.search(r"\s", token),
                "Short-lived Android Publisher access token missing")
        self.token = token
        self.opener = build_opener(NoRedirect())

    def call(self, operation, method, suffix, value=None, *, upload=None, query=None):
        require(suffix.startswith("/") and "\\" not in suffix and "?" not in suffix,
                "Malformed hard-coded API route")
        require(value is None or upload is None, "Invalid provider body")
        prefix = "/upload" if upload is not None else ""
        path = prefix + "/androidpublisher/v3/applications/" + PACKAGE + suffix
        url = API + path + ("?" + urlencode(query) if query else "")
        headers = {"Authorization": "Bearer " + self.token, "Accept": "application/json"}
        payload = None
        if upload is not None:
            require(upload.is_file() and not upload.is_symlink() and 0 < upload.stat().st_size <= MAX_AAB,
                    "Invalid bounded signed AAB")
            payload = upload.read_bytes()
            headers["Content-Type"] = "application/octet-stream"
        elif value is not None:
            payload = canonical(value)
            headers["Content-Type"] = "application/json"
        request = Request(url, data=payload, headers=headers, method=method)
        try:
            with self.opener.open(request, timeout=180 if upload is not None else 60) as response:
                raw = response.read(MAX_RESPONSE + 1)
                require(len(raw) <= MAX_RESPONSE, "Oversized provider response")
                return decode(raw) if raw else {}
        except HTTPError as failure:
            # Never echo an API message (could contain sensitive edit IDs or unexpected content).
            # Even an HTTP status does not justify repeating an upload/commit.
            raise ProviderHTTP(operation, failure.code) from None
        except (OSError, URLError, TimeoutError, json.JSONDecodeError):
            raise ProviderTransport(f"{operation}: response unavailable; no automatic mutation retry") from None

    def insert(self):
        result = self.call("create inspection edit", "POST", "/edits", {})
        value = result.get("id")
        require(isinstance(value, str) and EDIT.fullmatch(value), "Invalid edit identity")
        return value

    def delete(self, edit):
        self.call("discard own inspection edit", "DELETE", "/edits/" + edit)

    def tracks(self, edit):
        return rows(self.call("list tracks", "GET", "/edits/" + edit + "/tracks"), "tracks")

    def bundles(self, edit):
        return rows(self.call("list bundles", "GET", "/edits/" + edit + "/bundles"), "bundles")

    def apks(self, edit):
        return rows(self.call("list APKs", "GET", "/edits/" + edit + "/apks"), "apks")

    def lifecycle(self, track):
        return rows(self.call("read release lifecycle", "GET",
                              "/tracks/" + quote(track, safe="") + "/releases"), "releases")

    def upload(self, edit, path):
        return self.call("upload signed AAB", "POST", "/edits/" + edit + "/bundles",
                         upload=path, query={"uploadType": "media"})

    def set_track(self, edit, value):
        require(value.get("track") == TRACK, "Only the approved closed Alpha track can change")
        return self.call("set closed Alpha release", "PUT", "/edits/" + edit + "/tracks/" + TRACK, value)

    def get_track(self, edit):
        return self.call("read staged closed Alpha release", "GET", "/edits/" + edit + "/tracks/" + TRACK)

    def validate(self, edit):
        return self.call("validate edit", "POST", "/edits/" + edit + ":validate")

    def commit(self, edit):
        # Google's default would cancel existing review. Never use that default.
        return self.call("commit closed Alpha release", "POST", "/edits/" + edit + ":commit",
                         query={"changesInReviewBehavior": "ERROR_IF_IN_REVIEW", "changesNotSentForReview": "false"})


def checked_lifecycle(client, track):
    """Validate provider response before treating it as complete evidence."""
    lifecycle = client.lifecycle(track)
    require(isinstance(lifecycle, list) and len(lifecycle) < 20,
            "Provider lifecycle list may be incomplete")
    result = []
    for release in lifecycle:
        require(isinstance(release, dict) and release.get("track") == track,
                "Unexpected provider lifecycle track")
        state = release.get("releaseLifecycleState")
        require(isinstance(state, str) and state in LIFECYCLE_STATES,
                "Unknown provider lifecycle")
        codes = [code(a.get("versionCode")) for a in rows(release, "activeArtifacts")]
        require(len(codes) == len(set(codes)), "Duplicate lifecycle artifact")
        result.append((state, codes))
    return result


def lifecycle_error(error):
    if isinstance(error, ProviderHTTP):
        if error.status in (401, 403):
            return "ACCESS_DENIED"
        if error.status == 429 or 500 <= error.status <= 599:
            return "TEMPORARILY_UNAVAILABLE"
        return "HTTP_UNKNOWN"
    if isinstance(error, ProviderTransport):
        return "TEMPORARILY_UNAVAILABLE"
    return "INVALID_OR_INCOMPLETE_RESPONSE"


def observe_commit(client, requested, *, sleeper=None):
    """Read-only exact accepted build; retain acceptance if observation fails."""
    sleeper = sleeper or time.sleep
    last_state = None
    last_error = None
    raw_at = None
    attempts = 0
    for delay in OBSERVE_DELAYS:
        if delay:
            sleeper(delay)
        attempts += 1
        try:
            releases = checked_lifecycle(client, TRACK)
            matches = [state for state, codes in releases if requested in codes]
            require(len(matches) <= 1, "Ambiguous provider release lifecycle")
            last_state = matches[0] if matches else None
            last_error = None
            raw_at = now_utc()
            if last_state in (PUB, REVIEW, APPROVED, REJECTED):
                break
        except Hold as error:
            last_state = None
            last_error = lifecycle_error(error)
            raw_at = now_utc()
            if last_error != "TEMPORARILY_UNAVAILABLE":
                break
    if last_error:
        status = "ACCEPTED_LIFECYCLE_" + last_error
    elif last_state in (PUB, REVIEW, APPROVED, REJECTED):
        status = last_state
    elif last_state is None:
        status = "ACCEPTED_PROCESSING_NOT_YET_VISIBLE"
    else:
        # Immediate NOT_SENT/DRAFT/UNSPECIFIED is not proof of a manual
        # action. Preserve raw observation distinct from current status.
        status = "ACCEPTED_REVIEW_NOT_YET_CONFIRMED"
    return {"provider_lifecycle": status,
            "provider_raw_lifecycle": last_state,
            "lifecycle_observation_error": last_error,
            "lifecycle_observed_at_utc": raw_at,
            "lifecycle_observation_attempts": attempts,
            "availability_verified": last_state == PUB}


def snapshot(client, edit, requested, baseline):
    """Read all tracks/versions and live lifecycle; refuse any draft/staged/pending ambiguity."""
    tracks = client.tracks(edit)
    by_name = {}
    for item in tracks:
        name = item.get("track")
        require(isinstance(name, str) and re.fullmatch(r"[A-Za-z0-9_.:-]{1,128}", name)
                and name not in by_name, "Malformed or duplicate track identity")
        by_name[name] = item
    require(TRACK in by_name, "Approved existing closed Alpha track not returned")
    bundles = client.bundles(edit)
    apks = client.apks(edit)
    all_codes = set()
    seen_bundle = {}
    for item in bundles:
        n = code(item.get("versionCode"))
        digest = item.get("sha256")
        require(isinstance(digest, str) and HEX.fullmatch(digest.lower()) and n not in seen_bundle,
                "Malformed or duplicate provider bundle record")
        seen_bundle[n] = digest.lower()
        all_codes.add(n)
    for item in apks:
        all_codes.add(code(item.get("versionCode")))
    active = {}
    for name, item in by_name.items():
        release_rows = rows(item, "releases")
        edit_codes = set()
        for release in release_rows:
            require(release.get("status") == "completed" and not release.get("countryTargeting")
                    and release.get("userFraction") is None,
                    "A current draft, partial rollout, or other noncompleted track requires review")
            versions = release.get("versionCodes")
            require(isinstance(versions, list) and versions, "Missing active track versionCodes")
            edit_codes.update(code(v) for v in versions)
            all_codes.update(edit_codes)
        try:
            lifecycle_rows = checked_lifecycle(client, name)
        except Hold as error:
            # Preserve full preflight; a denied read is not an unpublished
            # release and must not leak other track identifiers.
            scope = "Alpha" if name == TRACK else "non-Alpha"
            raise Hold(f"{scope} lifecycle unobservable ({lifecycle_error(error)}); "
                       "publication status unknown; upload held") from None
        lifecycle_codes = set()
        for state, codes in lifecycle_rows:
            require(state != UNSPECIFIED, "Provider lifecycle unspecified; publication status unknown; upload held")
            require(state == PUB, "Pending review, draft, unpublished or rejected release exists")
            lifecycle_codes.update(codes)
            all_codes.update(lifecycle_codes)
        require(edit_codes <= lifecycle_codes, "Current track baseline publication not verified; upload held")
        active[name] = release_rows
    target = active[TRACK]
    require(len(target) == 1 and len(target[0]["versionCodes"]) == 1,
            "Closed Alpha track must have one completed single-bundle baseline")
    current = code(target[0]["versionCodes"][0])
    require(current in seen_bundle, "Current Alpha baseline is not verified")
    require(requested > max(all_codes | {baseline}), "Version already allocated or not monotone; no upload")
    return {
        "track": TRACK,
        "current_code": current,
        "maximum_code": max(all_codes),
        "bundle_shas": {str(n): digest for n, digest in seen_bundle.items()},
        "tracks": active,
        "digest": sha(canonical({"tracks": active, "bundles": seen_bundle, "apks": apks})),
    }


def inspect(client):
    """One-time discovery uses an ephemeral own edit, never commits an edit."""
    edit = client.insert()
    try:
        tracks = client.tracks(edit)
        bundles = client.bundles(edit)
        apks = client.apks(edit)
        # Public Actions logs must not reveal other track identifiers or
        # descriptions. Verify lifecycle access for every known track, but
        # return only the requested Alpha's state and the max allocated code.
        alpha = None
        seen = set()
        all_codes = {code(row.get("versionCode")) for row in bundles + apks}
        lifecycle_pending = False
        lifecycle_unknown = False
        unreadable = 0
        non_alpha_errors = {}
        for row in tracks:
            name = row.get("track")
            require(isinstance(name, str) and re.fullmatch(r"[A-Za-z0-9_.:-]{1,128}", name)
                    and name not in seen, "Malformed provider track identity")
            seen.add(name)
            active = rows(row, "releases")
            codes = sorted(code(v) for release in active for v in release.get("versionCodes", []))
            all_codes.update(codes)
            observed = []
            error_kind = None
            try:
                lifecycle = checked_lifecycle(client, name)
            except Hold as error:
                lifecycle_unknown = True
                unreadable += 1
                error_kind = lifecycle_error(error)
                if name != TRACK:
                    non_alpha_errors[error_kind] = non_alpha_errors.get(error_kind, 0) + 1
                lifecycle = []
            for state, artifact_codes in lifecycle:
                all_codes.update(artifact_codes)
                observed.extend({"build": n, "state": state} for n in artifact_codes)
            states = [state for state, _ in lifecycle]
            lifecycle_pending |= any(state != PUB and state != UNSPECIFIED for state in states)
            lifecycle_unknown |= UNSPECIFIED in states or not set(codes) <= {r["build"] for r in observed}
            if name == TRACK:
                statuses = [release.get("status") for release in active]
                require(all(status in ("completed", "draft", "inProgress", "halted", "statusUnspecified")
                            for status in statuses), "Unknown provider track release state")
                alpha = {"id": TRACK, "active_codes": codes, "statuses": statuses,
                         "lifecycle": states if error_kind is None else None,
                         "lifecycle_observations": observed,
                         "lifecycle_error": error_kind,
                         "observed_at_utc": now_utc()}
        return {
            "package": PACKAGE,
            "api_tracks_bundles_apks_lifecycle_read": not lifecycle_unknown,
            "unreadable_lifecycle_track_count": unreadable,
            "non_alpha_lifecycle_error_counts": non_alpha_errors,
            "requested_existing_alpha": alpha,
            "maximum_visible_code": max(all_codes, default=0),
            "maximum_code_complete": not lifecycle_unknown,
            "pending_release_exists": True if lifecycle_pending else (None if lifecycle_unknown else False),
            "note": "Inspection only; unavailable lifecycle is unknown, not unpublished. No review action inferred.",
        }
    finally:
        client.delete(edit)


def preflight(client, requested, baseline):
    edit = client.insert()
    try:
        plan = snapshot(client, edit, requested, baseline)
        # Only public/candidate-independent evidence in workflow outputs.
        return {k: plan[k] for k in ("track", "current_code", "maximum_code", "digest")}
    finally:
        client.delete(edit)


def release_body(version, requested, notes, previous):
    require(TRACK == "alpha" and isinstance(notes, list) and notes, "Invalid release notes")
    priority = previous.get("inAppUpdatePriority", 0)
    require(type(priority) is int and 0 <= priority <= 5, "Unexpected existing release priority")
    # The exact new AAB supersedes the existing full single-bundle Alpha release.
    # No change to country targeting, tester lists, rollout fraction or any other track.
    return {"track": TRACK, "releases": [{
        "name": version,
        "versionCodes": [str(requested)],
        "releaseNotes": notes,
        "status": "completed",
        "inAppUpdatePriority": priority,
    }]}


def verify_staged(track, expected):
    require(track.get("track") == TRACK and len(rows(track, "releases")) == 1, "Wrong staged release")
    observed = track["releases"][0]
    wanted = expected["releases"][0]
    notes = rows(observed, "releaseNotes")
    require(len(notes) == len(wanted["releaseNotes"])
            and sorted(notes, key=lambda row: row.get("language", "")) ==
                sorted(wanted["releaseNotes"], key=lambda row: row["language"]),
            "Provider changed release notes")
    require(all(observed.get(k) == wanted[k] for k in ("name", "versionCodes", "status"))
            and observed.get("inAppUpdatePriority", 0) == wanted["inAppUpdatePriority"]
            and not observed.get("countryTargeting") and observed.get("userFraction") is None,
            "Provider changed version, status or rollout semantics")


def deliver(client, requested, baseline, version, signed, signed_sha, notes, prior):
    """One single attempt. Once any mutation may have happened, leave an ambiguous edit untouched."""
    require(signed.is_file() and not signed.is_symlink() and sha_file(signed) == signed_sha,
            "Exact signed bundle changed")
    edit = client.insert()
    mutation_started = False
    try:
        current = snapshot(client, edit, requested, baseline)
        require({k: current[k] for k in ("track", "current_code", "maximum_code", "digest")} == prior,
                "Provider state changed after preflight; no upload")
        expected = release_body(version, requested, notes, current["tracks"][TRACK][0])
        mutation_started = True  # durable GitHub intent already exists before this function is called
        uploaded = client.upload(edit, signed)
        require(code(uploaded.get("versionCode")) == requested and
                isinstance(uploaded.get("sha256"), str) and uploaded["sha256"].lower() == signed_sha,
                "Provider upload response differs from signed AAB; stop")
        verify_staged(client.set_track(edit, expected), expected)
        verify_staged(client.get_track(edit), expected)
        validated = client.validate(edit)
        require(validated.get("id") == edit, "Provider did not validate the exact edit")
        committed = client.commit(edit)
        require(committed.get("id") == edit, "Commit response not for exact edit; stop")
    finally:
        if not mutation_started:
            client.delete(edit)
    # A confirmed commit receipt survives subsequent lifecycle-read failure.
    # The ledger's "done" means accepted, not available to testers.
    accepted_at = now_utc()
    observation = observe_commit(client, requested)
    return {"package": PACKAGE, "track": TRACK, "version": version, "build": requested,
            "signed_sha256": signed_sha, "notes_sha256": sha(canonical(notes)),
            "commit_accepted": True, "commit_accepted_at_utc": accepted_at, **observation}



if __name__ == "__main__":
    # Runtime entrypoints use only the short-lived job token, never a JSON key.
    try:
        client = Publisher(os.environ.get("OCF_PLAY_ACCESS_TOKEN", ""))
        action = sys.argv[1]
        if action == "inspect" and len(sys.argv) == 2:
            print(json.dumps(inspect(client), sort_keys=True))
        elif action == "preflight" and len(sys.argv) == 5:
            result = preflight(client, code(sys.argv[2]), code(sys.argv[3]))
            Path(sys.argv[4]).write_bytes(canonical(result))
        elif action == "deliver" and len(sys.argv) == 10:
            result = deliver(client, code(sys.argv[2]), code(sys.argv[3]), sys.argv[4],
                             Path(sys.argv[5]), sys.argv[6], decode(Path(sys.argv[7]).read_bytes()),
                             decode(Path(sys.argv[8]).read_bytes()))
            Path(sys.argv[9]).write_bytes(canonical(result))
            print(json.dumps(result, sort_keys=True))
        else:
            raise Hold("Invalid operation")
    except (Hold, OSError, ValueError, KeyError, TypeError, IndexError) as error:
        # Only our controlled messages are safe to print.
        sys.exit(str(error) if isinstance(error, Hold) else "Play operation stopped; no automatic retry")
