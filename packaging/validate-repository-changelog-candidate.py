#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Read-only verifier for the scheduled ordinary-release changelog automation.

The caller supplies fresh public release/tag evidence and the verified hosted
reconciliation artifact. This never creates/merges a PR or admits a release.
"""
import argparse
import hashlib
import importlib
import json
from pathlib import Path
import re
import subprocess

import android_release_abi as android_abi
sync=importlib.import_module("sync-repository-changelog")
replay=importlib.import_module("replay-preview-release")

def exact_file(path, maximum=8*1024*1024):
    if not path.is_file() or path.is_symlink() or not 0<path.stat().st_size<=maximum:
        raise ValueError("Missing bounded regular file: "+path.name)
    return path.read_bytes()

def digest(data):
    return hashlib.sha256(data).hexdigest()

def validate_assets(release,version,selected=android_abi.LEGACY_PROFILE):
    android_abi.abis(selected)
    root="https://github.com/ocfproject-org/ocf-app/releases"
    if release.get("html_url")!=root+"/tag/"+version:
        raise ValueError("Unexpected public release repository")
    a=release.get("assets")
    if not isinstance(a,list) or len(a)!=(16 if selected==android_abi.TRIPLE_PROFILE else 13):
        raise ValueError("Require complete ordinary paired public release")
    expected={"OCF-ANDROID-PREVIEW-UPDATE.json","OCF-ANDROID-UPDATE.json",
        "SHA256SUMS.txt","SHA256SUMS-linux.txt","SHA256SUMS-windows.txt"}
    prefix=f"ocf-preview_{version[1:]}"
    for suffix in ("android_arm64.apk","android_x64.apk","linux_amd64.deb",
                   "windows-x64.zip","windows-x64-setup.exe"):
        name=prefix+"_"+suffix
        expected.add(name)
        if suffix.endswith((".apk",".exe")):expected.add(name+".sha256")
    if selected==android_abi.TRIPLE_PROFILE:
        name=prefix+"_android_armv7.apk"
        expected.update({name,name+".sha256","OCF-ANDROID-PREVIEW-UPDATE-ARMV7.json"})
    if set(row.get("name") for row in a)!=expected:
        raise ValueError("Incomplete or unexpected installer inventory")
    for row in a:
        if (row.get("browser_download_url")!=root+"/download/"+version+"/"+row["name"]
                or row.get("state")!="uploaded" or type(row.get("size")) is not int
                or row["size"]<=0 or not re.fullmatch(r"sha256:[a-f0-9]{64}",row.get("digest") or "")):
            raise ValueError("Invalid public asset evidence")
    by={row["name"]:row for row in a}
    if by["OCF-ANDROID-PREVIEW-UPDATE.json"]["digest"]!=by["OCF-ANDROID-UPDATE.json"]["digest"]:
        raise ValueError("Updater receipt aliases differ")


def validate_chapters(old,candidate,frozen,version,inserted):
    intro,unreleased,old_chapters=sync.sections(old)
    new_intro,new_unreleased,new_chapters=sync.sections(candidate)
    _,_,frozen_chapters=sync.sections(frozen)
    newest=int(version.rsplit(".",1)[1])
    additions=new_chapters.keys()-old_chapters.keys()
    if ((intro,unreleased)!=(new_intro,new_unreleased)
            or not old_chapters.keys()<new_chapters.keys()
            or any(new_chapters[k]!=v for k,v in old_chapters.items())
            or len(additions)!=inserted or newest not in additions
            or max(new_chapters)!=newest
            or any(k not in frozen_chapters or new_chapters[k]!=frozen_chapters[k]
                   for k in additions)):
        raise ValueError("Not an exact additive published chapter")


def check(repo,artifact,release,tag):
    git=lambda *args:subprocess.check_output(
        ["git","--no-replace-objects","-C",str(repo),*args])
    if git("status","--porcelain","--untracked-files=no"):
        raise ValueError("Need a clean tracked base checkout")
    receipt=json.loads(exact_file(artifact/"receipt.json",65536))
    required={"base","latest_published","release_source","frozen_sha256",
              "changelog_sha256","inserted","locale_sha256"}
    if not isinstance(receipt,dict) or set(receipt)!=required:
        raise ValueError("Unexpected reconciliation receipt")
    base=receipt["base"];source=receipt["release_source"];version=receipt["latest_published"]
    if (not all(isinstance(x,str) and re.fullmatch(r"[a-f0-9]{40}",x) for x in (base,source))
            or not re.fullmatch(r"v0\.1\.0-alpha\.[1-9][0-9]*",version)
            or git("rev-parse","HEAD").decode().strip()!=base
            or type(receipt["inserted"]) is not int or receipt["inserted"]<1):
        raise ValueError("Artifact does not bind this exact current base and a real addition")
    current_history=git("rev-list","--first-parent",base).decode().splitlines()
    if source not in current_history:
        raise ValueError("Published release is not an ancestor of the current base")
    notes=importlib.import_module("render-github-prerelease-notes")
    _,frozen,_=replay.replay(version,source,tag,[release],
        git("rev-list","--first-parent",source).decode().splitlines(),
        lambda previous:notes.render(repo,previous,source,version[1:]).encode())
    if digest(frozen)!=receipt["frozen_sha256"]:
        raise ValueError("Public frozen changelog differs from receipt")
    validate_assets(release,version,android_abi.from_git(repo,source,'github-preview'))
    raw=exact_file(artifact/"CHANGELOG.md")
    if digest(raw)!=receipt["changelog_sha256"]:
        raise ValueError("Artifact changelog digest differs")
    old=git("show",base+":CHANGELOG.md").decode()
    validate_chapters(old,raw.decode(),frozen.decode(),version,receipt["inserted"])
    features=sync.load_feature_templates(repo)
    paths=sync.PACK_PATHS
    if set(receipt["locale_sha256"])!={Path(p).name for p in paths.values()}:
        raise ValueError("Incomplete localized artifact")
    for locale,path in paths.items():
        name=Path(path).name;result=exact_file(artifact/"locales"/name)
        if (digest(result)!=receipt["locale_sha256"][name]
                or result!=sync.reconcile_pack(raw.decode(),git("show",base+":"+path),locale,features)):
            raise ValueError("Non-additive or unreviewed locale history: "+locale)
    return {"base":base,"source":source,"version":version,"inserted":receipt["inserted"],
        "artifact_changelog_sha256":digest(raw),"complete_asset_metadata":True,
        "full_public_bytes_must_be_verified_separately":True,"publication_authorized":False}

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ("repo","artifact","release","tag"):
        parser.add_argument("--"+name,type=Path,required=True)
    a=parser.parse_args()
    try:
        print(json.dumps(check(a.repo,a.artifact,
              json.loads(exact_file(a.release)),json.loads(exact_file(a.tag,65536))),sort_keys=True))
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError) as error:
        parser.error(str(error))
