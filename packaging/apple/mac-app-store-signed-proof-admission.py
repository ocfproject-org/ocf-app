#!/usr/bin/env python3
"""Exact held Mac signed-only archive proof admission. No Store upload."""
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT=Path(__file__).resolve().parents[2]
POLICY=ROOT/"packaging/apple/mac-app-store-signed-proof-policy.json"
REPO="ocfproject-org/ocf-app"
WORKFLOW=".github/workflows/apple-mac-app-store-signed-proof.yml"
NATIVE_WORKFLOW=".github/workflows/apple-mac-app-store-native-rehearsal.yml"
PRODUCT="9018df3f1065520885e96a1d0026b493d4daf676"
TAG="v0.1.0-alpha.295"
BUILD=295
P=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location("exact_ci",P/"autonomous-qa-ci.py")
ci=importlib.util.module_from_spec(spec);spec.loader.exec_module(ci)


def require(value,message):
    if not value:raise ValueError(message)


def digest(obj):
    return hashlib.sha256(json.dumps(obj,sort_keys=True,separators=(",",":")).encode()).hexdigest()


def load_policy(path=POLICY, *, require_admitted=True):
    d=json.loads(path.read_text())
    require(set(d)=={"schema","purpose","admitted","candidate","environment","holds"} and d["schema"]==1 and type(d["admitted"]) is bool,"Malformed proof policy")
    require(d["purpose"]=="exact private Mac Store signed-package proof only; no upload, distribution or native-user acceptance claim","Wrong proof purpose")
    if require_admitted:require(d["admitted"] is True,"Signed-only Mac proof still held")
    require(d["holds"]=={"public_store_unchanged":True,"direct_notarization_unchanged":True,"ios_internal_unchanged":True,"no_upload":True,"no_distribution":True},"Existing delivery holds changed")
    c=d["candidate"]
    require(c["source"]==PRODUCT and c["tag"]==TAG and c["build"]==BUILD and c["release_id"]==498928665 and c["runner"]=="macos-26-intel","Wrong exact held product")
    require(c["native_job"]["id"]==160842623200 and c["native_run"]["id"]==52020040115 and c["native_log_sha256"]=="da9d8f2457c8785397cb8510665bcd663971c56d2f688b4da3b5261347697e4e" and c["actual_native_receipt_sha256"]=="79c10861c5a2516b5f480f9d94c40cce77e94f6f7fae70732ca08ce065a5e7f4","Actual native proof pin changed")
    require(c["release_receipt_sha256"]=="1784998bae89a8c7aed8bb411385f1b9c2fde9ddd4745762efc958e98068bb89" and c["ci_receipt_sha256"]=="5336c39273accb8a6e93a5a2bc83e1f029d214a88792d33910872e9f4e27478b","Exact release/CI proof pin changed")
    return d


def context(d,env, *, workflow=WORKFLOW, scope="mac-store-signed-proof-only"):
    require((workflow,scope) in ((WORKFLOW,"mac-store-signed-proof-only"),(".github/workflows/apple-mac-store-autonomous-proof.yml","mac-store-autonomous-proof-only")),"Unrecognized Mac proof scope")
    exact={"GITHUB_ACTIONS":"true","GITHUB_REPOSITORY":REPO,"GITHUB_EVENT_NAME":"workflow_dispatch","GITHUB_REF":"refs/heads/main","GITHUB_REF_PROTECTED":"true","GITHUB_RUN_ATTEMPT":"1","GITHUB_WORKFLOW_REF":REPO+"/"+workflow+"@refs/heads/main","OCF_MAC_SIGNED_PROOF_SCOPE":scope,"OCF_MAC_SIGNED_PROOF_ENABLED":"true","OCF_REVIEWED_SHA":PRODUCT,"OCF_APPLE_BUILD_NUMBER":str(BUILD),"OCF_APPLE_VERSION":"0.1.0"}
    require(all(env.get(k)==v for k,v in exact.items()),"Wrong protected signed-only workflow context")
    require(all(env.get(k)!="true" for k in ("OCF_PUBLIC_STORE_SIGNING_ENABLED","OCF_PUBLIC_STORE_UPLOAD_ENABLED","OCF_DIRECT_MAC_SIGNING_ENABLED","OCF_DIRECT_NOTARIZATION_ENABLED","OCF_IOS_AUTONOMOUS_SIGNING_ENABLED","OCF_IOS_AUTONOMOUS_UPLOAD_ENABLED")),"Another Apple delivery lane is enabled")
    control=env.get("OCF_APPROVED_WORKFLOW_SHA","")
    require(re.fullmatch(r"[0-9a-f]{40}",control) and env.get("GITHUB_SHA")==control and re.fullmatch(r"[1-9][0-9]*",env.get("GITHUB_RUN_ID","")),"Wrong protected control SHA or run")
    return control


def git_check(d,control):
    def git(*args):
        return subprocess.check_output(["git","--no-replace-objects","-C",str(ROOT),*args],text=True).strip()
    c=d["candidate"]
    require(git("rev-parse","HEAD")==control and git("rev-parse",TAG+"^{}")==PRODUCT,"Exact protected candidate/tag changed")
    subprocess.run(["git","--no-replace-objects","-C",str(ROOT),"merge-base","--is-ancestor",PRODUCT,control],check=True)
    require(git("rev-parse",c["ci_head"]+"^{tree}")==git("rev-parse",PRODUCT+"^{tree}"),"Independent CI tree differs")
    # New proof orchestration may live on later protected control source, but
    # all actual product/profile/package/runtime helpers remain byte-identical.
    for path in (NATIVE_WORKFLOW,"packaging/apple/release.py","packaging/apple/mac-app-store-release.py","packaging/apple/mac-app-store-runtime-check.sh","packaging/apple/verify-runtime-native-exports.py","packaging/apple/verify-ordinary-native-exports.py","packaging/apple/verify-native-localized-permissions.py","packaging/apple/prepare-production.py","packaging/regular-locale-payload.py","macos/Runner/Release.entitlements","macos/Runner.xcodeproj/project.pbxproj"):
        require(git("rev-parse",PRODUCT+":"+path)==git("rev-parse",control+":"+path),"Exact product/native verifier changed")


def metadata(d,read=ci.receive):
    c=d["candidate"]
    ci.verify_checks({"candidate":c},read=read)
    run=read("actions/runs/52020040115")
    job=read("actions/jobs/160842623200")
    live_run={k:run[k] for k in ("id","path","head_branch","head_sha","status","conclusion","event","run_attempt")}
    live_job=ci.ordered_job_receipt(job)
    require(live_run==c["native_run"] and digest(live_run)==c["native_run_sha256"] and live_job==c["native_job"] and digest(live_job)==c["native_job_sha256"],"Actual reviewed native job/run evidence changed")
    require(live_job["labels"]==[c["runner"]] and live_run["head_sha"]==PRODUCT and live_run["run_attempt"]==1,"Unqualified native rehearsal")
    # Actual direct public raw log and terminal proof are independently pinned
    # above; no general cross-run raw-log permission or supplied-hash fallback.
    e=read("environments/apple-testflight");b=read("environments/apple-testflight/deployment-branch-policies")
    expected=d["environment"]
    require(e.get("id")==expected["id"] and e.get("name")=="apple-testflight" and e.get("can_admins_bypass") is False and e.get("deployment_branch_policy")=={"protected_branches":False,"custom_branch_policies":True},"Shared protected environment changed")
    rules=e.get("protection_rules",[])
    require(sorted(r.get("type") for r in rules)==["branch_policy","required_reviewers"],"Existing required owner review changed")
    reviewers=next(r["reviewers"] for r in rules if r["type"]=="required_reviewers")
    require(len(reviewers)==1 and reviewers[0]["type"]=="User" and reviewers[0]["reviewer"]["id"]==expected["reviewer_id"] and reviewers[0]["reviewer"]["login"]==expected["required_reviewers"][0],"Actual owner reviewer changed")
    rows=b.get("branch_policies",[])
    require(b.get("total_count")==1 and len(rows)==1 and rows[0]["id"]==expected["branch_policy_id"] and rows[0]["name"]=="main" and rows[0]["type"]=="branch","Existing protected main-only branch changed")


def admission(env=None,check=True,path=POLICY):
    d=load_policy(path);control=context(d,dict(os.environ if env is None else env))
    if check:git_check(d,control);metadata(d)
    return d


if __name__=="__main__":
    try:admission();print("EXACT_MAC_SIGNED_ONLY_PROOF_ADMISSION_MATCHED_NO_UPLOAD")
    except (ValueError,OSError,KeyError,TypeError,subprocess.CalledProcessError):sys.exit("Mac signed-only proof admission not ready; no signing credentials permitted")
