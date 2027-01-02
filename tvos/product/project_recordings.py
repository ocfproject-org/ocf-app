#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Project only exact local, pinned public catalog metadata; never fetch audio."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SOURCE_SHA = "ad49e049bf49964a8ddf300a2352d58a66a4a99ccde553f6f1c1600fd2cc5eee"
REPOSITORY = "ocfproject-org/open-consciousness-functions-audio"
TAG = "audio-0.3.0"
COMMIT = "b9bc478b1fecf527b1c855809364ee9235753c78"
MANIFEST = "d8570d6083d7253a47da93f3cc6a819c19c8e1af7a21d9f4024bb8286793bab0"
MAX_BYTES = 128 * 1024 * 1024


def require(ok, message):
    if not ok:
        raise ValueError(message)


def text(value, maximum=512):
    require(isinstance(value, str) and 0 < len(value) <= maximum
            and not any(ord(c)<32 or ord(c)==127 for c in value), "Invalid fixed catalog text")
    return value


def projection(raw):
    require(hashlib.sha256(raw).hexdigest() == SOURCE_SHA, "Unreviewed catalog source")
    root = json.loads(raw)
    require(root["schema_version"] == 3 and root["distribution_repository"] == "https://github.com/"+REPOSITORY,
            "Wrong catalog publisher/schema")
    releases = [r for r in root["releases"] if r["tag"] == TAG]
    require(len(releases)==1, "Expected one exact current edition")
    r = releases[0]
    require(r["channel"]=="stable" and r["version"]=="0.3.0" and r["source_ocf_commit"]==COMMIT
            and r["publication_manifest_sha256"]==MANIFEST, "Unreviewed release identity")
    rows = []
    for kind, entries in (("function", r["functions"]), ("preparation-learning", r["preparations"])):
        require(len(entries)==(59 if kind=="function" else 1), "Incomplete current edition")
        for entry in entries:
            fid=entry.get("function_id")
            require((kind=="function" and isinstance(fid,str) and re.fullmatch(r"OCF-[A-Z]{3}-[0-9]{3}",fid))
                    or (kind=="preparation-learning" and fid is None and entry.get("session_kind")==kind),
                    "Wrong session kind")
            for s in entry["sessions"]:
                require(s["edition"]=="0.3.0" and s["locale"]=="en-US", "Unexpected edition/recorded language")
                assets=[a for a in s["assets"] if a["format"]=="mp3"]
                require(len(assets)==1,"Ambiguous canonical MP3")
                a=assets[0];ident=a["asset_id"];digest=a["sha256"];filename=a["filename"]
                require(re.fullmatch(r"asset-[a-f0-9]{64}",ident) and re.fullmatch(r"[a-f0-9]{64}",digest)
                        and re.fullmatch(r"[a-zA-Z0-9_.-]{1,240}\.mp3",filename)
                        and a["download_url"]==f"https://github.com/{REPOSITORY}/releases/download/{TAG}/{filename}"
                        and a["channels"]==2 and type(a["size_bytes"]) is int and 0<a["size_bytes"]<=MAX_BYTES
                        and type(a["duration_seconds"]) in (int,float) and math.isfinite(a["duration_seconds"])
                        and a["duration_seconds"]>0 and ident in r["asset_order"],"Unverified recording identity")
                rows.append(dict(id=ident,kind=kind,functionID=fid,title=text(s["title"]),
                    locale=s["locale"],voice=text(s["voice_name"]),tag=TAG,edition=s["edition"],
                    sourceCommit=COMMIT,manifestSHA256=MANIFEST,sha256=digest,bytes=a["size_bytes"],
                    duration=a["duration_seconds"],filename=filename,format="mp3"))
    require(len(rows)==60 and len({x["id"] for x in rows})==60
            and len({x["functionID"] for x in rows if x["kind"]=="function"})==59,
            "Incomplete or duplicate original MP3 entries")
    return {"schema":1,"sourceSHA256":SOURCE_SHA,"recordings":rows}


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--check",action="store_true")
    args=parser.parse_args()
    result=(json.dumps(projection((ROOT/"assets/catalog/catalog.json").read_bytes()),ensure_ascii=False,indent=2)+"\n").encode()
    target=HERE/"Resources"/"Recordings.json"
    if args.check:
        require(target.read_bytes()==result,"Stale projected recording catalog")
    else:
        target.write_bytes(result)
    print("Verified local metadata projection",len(result),hashlib.sha256(result).hexdigest())


if __name__=="__main__":
    main()
