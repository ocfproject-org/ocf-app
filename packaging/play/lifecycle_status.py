#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Dormant read-only Alpha status primitives. No CLI, workflow or credential wiring.

A future separately authorized read-only workflow must bind the exact
protected identity before acquiring a token, verify the immutable delivery
receipt, and authenticate previously retained status evidence independently.
This module cannot publish, reserve, attach a build, or alter an edit.
"""
from dataclasses import dataclass, field
from datetime import datetime, timezone
import json
import re
from urllib.request import Request, build_opener
from urllib.error import HTTPError, URLError

import ledger
from publisher import (API, PACKAGE, TRACK, PUB, UNSPECIFIED, LIFECYCLE_STATES,
                       MAX_RESPONSE, NoRedirect, Hold, ProviderHTTP,
                       ProviderTransport, require, code, canonical, sha,
                       decode, rows, checked_lifecycle, lifecycle_error)

_VERIFIED_RECEIPT_MARKER = object()

URL = (f"{API}/androidpublisher/v3/applications/{PACKAGE}"
       f"/tracks/{TRACK}/releases")


@dataclass(frozen=True)
class Accepted:
    build: int
    source: str
    workflow_run_id: int
    signed_sha256: str
    done_sha256: str
    _marker: object = field(repr=False, compare=False, default=None)


def accepted_from_verified_ledger(build):
    """Require exact an attested intent/done pair and successful original run.

    ledger.refs independently checks canonical blobs, remote inventory and
    both original writer attestations. Do not take caller-supplied receipt
    JSON as authenticated evidence. Later unresolved intents do not block
    this read-only operation and cannot be resolved by it.
    """
    build = code(build)
    entries = ledger.refs()
    intent = entries.get((build, "intent"))
    done = entries.get((build, "done"))
    require(intent is not None and done is not None, "Exact accepted delivery receipt missing")
    ledger.record(intent)
    ledger.record(done)
    require(intent["phase"] == "intent" and done["phase"] == "done"
            and intent["build"] == done["build"] == build
            and {k:v for k,v in done.items() if k not in ledger.DONE and k != "phase"}
                == {k:v for k,v in intent.items() if k != "phase"},
            "Accepted delivery does not bind exact intent")
    # Existing history check verifies exact past workflow identity and
    # unchanged current uploader workflow blob; do not bypass it.
    run = ledger.current_identity(intent)
    require(run.get("status") == "completed" and run.get("conclusion") == "success",
            "Original delivery run not verified successful")
    return Accepted(build, done["source"], done["workflow_run_id"],
                    done["signed_sha256"], sha(canonical(done)), _VERIFIED_RECEIPT_MARKER)


class AlphaLifecycleReader:
    """One fixed HTTPS GET method; no paths, body, edits or redirect forwarding."""
    def __init__(self, accepted, token):
        # Reject unverified caller-constructed receipt data before a token
        # becomes usable by the reader. Runtime auth remains external.
        self.accepted_identity=receipt_identity(accepted)
        require(isinstance(token,str) and 20 <= len(token) <= 5000
                and not re.search(r"\s",token), "Missing short-lived reader token")
        self.token=token
        self.opener=build_opener(NoRedirect())

    def lifecycle(self, track):
        require(track==TRACK,"Only the exact closed Alpha track is observable")
        req=Request(URL,method="GET",headers={"Authorization":"Bearer "+self.token,
                                              "Accept":"application/json"})
        try:
            with self.opener.open(req,timeout=25) as response:
                raw=response.read(MAX_RESPONSE+1)
                require(len(raw)<=MAX_RESPONSE,"Oversize lifecycle response")
                return rows(decode(raw),"releases")
        except HTTPError as error:
            raise ProviderHTTP("read Alpha lifecycle",error.code) from None
        except (OSError,URLError,TimeoutError,json.JSONDecodeError,UnicodeDecodeError):
            raise ProviderTransport("read Alpha lifecycle unavailable") from None


def receipt_identity(accepted):
    require(isinstance(accepted,Accepted) and accepted._marker is _VERIFIED_RECEIPT_MARKER,
            "Verified accepted receipt required")
    return {"schema":1,"package":PACKAGE,"track":TRACK,
            "build":accepted.build,"source":accepted.source,
            "workflow_run_id":accepted.workflow_run_id,
            "signed_sha256":accepted.signed_sha256,"done_sha256":accepted.done_sha256}


def observe(accepted, reader):
    """One fresh GET for an exact accepted build; no dangerous retries.

    Result describes track-level observation at the timestamp, not physical
    installation. Absence may reflect obsolescence, not nonpublication.
    """
    identity=receipt_identity(accepted)
    if isinstance(reader,AlphaLifecycleReader):
        require(reader.accepted_identity==identity,"Reader bound to a different accepted receipt")
    state=None
    error=None
    kind="NOT_VISIBLE"
    try:
        lifecycle=checked_lifecycle(reader, TRACK)
        matches=[state for state,codes in lifecycle if accepted.build in codes]
        require(len(matches)<=1,"Ambiguous exact lifecycle")
        if matches:
            state=matches[0]
            kind="UNKNOWN" if state==UNSPECIFIED else "OBSERVED"
    except Hold as failure:
        error=lifecycle_error(failure)
        kind="UNKNOWN"
    return {**identity,"observed_at_utc":datetime.now(timezone.utc).isoformat(timespec="microseconds"),
            "observation":kind,"lifecycle_state":state,
            "observation_error":error,"availability_verified":kind=="OBSERVED" and state==PUB}


FIELDS={"observed_at_utc","observation","lifecycle_state","observation_error","availability_verified"}


def validate_observation(accepted, evidence):
    identity=receipt_identity(accepted)
    require(isinstance(evidence,dict) and set(evidence)==set(identity)|FIELDS
            and all(evidence[k]==v for k,v in identity.items()),"Status evidence identity differs")
    observed=evidence["observed_at_utc"]
    require(isinstance(observed,str) and observed.endswith("+00:00"),"Invalid status evidence time")
    try:
        instant=datetime.fromisoformat(observed)
    except ValueError:
        raise Hold("Invalid status evidence time") from None
    require(instant.tzinfo==timezone.utc,"Invalid status UTC time")
    kind,state,error=evidence["observation"],evidence["lifecycle_state"],evidence["observation_error"]
    require(kind in ("OBSERVED","NOT_VISIBLE","UNKNOWN"),"Invalid observation type")
    if kind=="OBSERVED":
        require(isinstance(state,str) and state in LIFECYCLE_STATES and state!=UNSPECIFIED and error is None,
                "Invalid observed lifecycle")
    elif kind=="NOT_VISIBLE":
        require(state is None and error is None,"Invalid absent lifecycle")
    else:
        require((state==UNSPECIFIED and error is None)
                or (state is None and error in {"ACCESS_DENIED","TEMPORARILY_UNAVAILABLE",
                                                "HTTP_UNKNOWN","INVALID_OR_INCOMPLETE_RESPONSE"}),
                "Invalid unknown lifecycle")
    require(type(evidence["availability_verified"]) is bool
            and evidence["availability_verified"]==(kind=="OBSERVED" and state==PUB),
            "Inconsistent availability evidence")
    return instant


def summarize(accepted, current, prior, *, verify_prior):
    """Keep prior publication evidence separate from current observation.

    Future protected caller supplies a verifier of each prior observation's
    exact trusted status-workflow artifact/attestation bytes. There is no
    default verifier, and this function neither stores nor authenticates
    prior status by itself. Current must be freshly returned by observe().
    """
    current_time=validate_observation(accepted,current)
    history=[]
    for evidence in prior:
        require(verify_prior(evidence) is True,"Prior status evidence not authenticated")
        instant=validate_observation(accepted,evidence)
        require(instant<current_time,"Prior status evidence is not earlier")
        history.append((instant,evidence))
    if current["availability_verified"]:
        history.append((current_time,current))
    published=[(instant,e) for instant,e in history if e["availability_verified"]]
    last=max(published,key=lambda pair:pair[0])[1] if published else None
    return {"current":current,
            "last_verified_publication":last}
