#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Source-review contract: existing Preview and closed-Alpha sequence only.

Never a signer, uploader, package admission or wider-promotion authority.
The existing protected control, independent real evidence and exact artifact
checks must still be evaluated by the caller. Do not set the full-qualified
marker merely because a pending-Alpha receipt is well formed.
"""
import hashlib,json,re,io,zipfile,pathlib

SHA=re.compile(r"[a-f0-9]{40}\Z");HEX=re.compile(r"[a-f0-9]{64}\Z")
PACKAGE="org.ocfproject.ocf"; TRACK="alpha"; PROFILE="armv7-arm64-x64"
SCOPE="existing-preview-and-closed-alpha-only"
# Owner-directed normal Preview/closed-Alpha scope: preserve the established
# release and signing safeguards, use the ported Labs/ordinary regression
# tests and actual installed/native/package observations. The previous held
# draft's additional all-device/all-ABI physical upgrade and migration matrix
# is not a prerequisite for this scope. Never claim it was performed.
CHECKS={
 "hosted_android":{"exact_source","actual_native_webview","synthetic_three_lane_audio","phase_seek_pause_saved_options"},
 "tv_remote":{"exact_tv_package_and_manifest_verified","ported_tv_navigation_regressions","existing_physical_tv_observations_reviewed","supplemental_tv_guest_precondition_recorded"},
 "preview_upgrade":{"all_three_static_abis","existing_package_and_certificate_unchanged","preview_and_play_backups_restored","restored_morning_and_pinned_voice_usable","storage_compatibility_reviewed","legacy_update_checks_retained"},
 "play_pre_delivery":{"all_three_abis","api24_and_api36_generated_splits","actual_play_shaped_split_install_and_visual_observation","existing_data_compatibility_reviewed","no_direct_installer","existing_closed_alpha_only"},
 "locale_assets":{"detailed_native_runtime_observed","approved_source_and_license_notices","guided_cue_and_asset_integrity_checks","normal_advertised_locale_checks_retained","existing_english_resources_unchanged","normal_frozen_notes_checks_retained","native_mixer_runtime_observed"},
 "required_ci":{"exact_proven_source","all_required_checks_success","reviewed_native_capability"},
 "activation_review":{"independent_receipts_reviewed","product_scope_unchanged","explicit_preview_and_play_candidate_authorization","ordinary_release_signing_and_rollback_checks_retained","existing_alpha_post_delivery_store_proof_required","preview_independent_of_store_proof","no_wider_promotion"},
}
STORE_CHECKS={"actual_store_identity_split_runtime","all_three_abis","upgrade_rollback_data_preserved","preview_and_play_backups_restored","actual_google_signed_copy","existing_closed_alpha_only","no_direct_installer","provider_readback_exact"}
MAX=65536

def require(condition,message):
 if not condition:raise ValueError(message)

def exact_sha(v,pattern):return isinstance(v,str) and pattern.fullmatch(v) and set(v)!={"0"}

def decode(raw):
 require(isinstance(raw,bytes) and 0<len(raw)<=MAX,"Receipt bounds")
 def unique(items):
  q={}
  for k,v in items:require(k not in q,"Duplicate receipt field");q[k]=v
  return q
 return json.loads(raw,object_pairs_hook=unique)

def sha(raw):return hashlib.sha256(raw).hexdigest()

def preflight(marker_bytes,receipts):
 m=decode(marker_bytes)
 require(set(m)=={"schema","phase","scope","source","abi_profile","receipts","store_proof"} and m["schema"]==1 and type(m["schema"]) is int and m["phase"]=="pre-delivery-reviewed" and m["scope"]==SCOPE and m["abi_profile"]==PROFILE and m["store_proof"]=="pending-after-existing-alpha" and exact_sha(m["source"],SHA),"Not a reviewed current Preview/Alpha pre-delivery contract")
 refs=m["receipts"];require(isinstance(refs,dict) and set(refs)==set(CHECKS) and set(receipts)==set(CHECKS) and all(exact_sha(v,HEX) for v in refs.values()) and len(set(refs.values()))==len(refs),"Missing or reused independent receipt")
 used=set()
 for kind,expected in refs.items():
  raw=receipts[kind];require(sha(raw)==expected,"Receipt byte identity differs")
  r=decode(raw);fields={"schema","kind","source","abi_profile","checks","evidence_sha256"}
  if kind=="activation_review":fields.add("reviewed_receipts")
  require(set(r)==fields and type(r["schema"]) is int and r["schema"]==1 and r["kind"]==kind and r["source"]==m["source"] and r["abi_profile"]==PROFILE,"Exact receipt scope differs")
  require(isinstance(r["checks"],dict) and set(r["checks"])==CHECKS[kind] and all(v is True for v in r["checks"].values()),"Incomplete or invented required check")
  evidence=r["evidence_sha256"];require(isinstance(evidence,list) and 1<=len(evidence)<=32 and all(exact_sha(v,HEX) for v in evidence) and len(set(evidence))==len(evidence) and not used.intersection(evidence),"Missing or reused actual evidence digest")
  used.update(evidence)
  if kind=="activation_review":require(r["reviewed_receipts"]=={k:v for k,v in refs.items() if k!=kind},"Activation review must bind every independent receipt")
 return {"source":m["source"],"preflight_sha256":sha(marker_bytes),"scope":SCOPE,"abi_profile":PROFILE,"store_proof":"pending-after-existing-alpha","publication_authorized":False,"wider_release_authorized":False}

def bind_existing_alpha(pre,artifact_bytes):
 a=decode(artifact_bytes);expected={"schema","source","preflight_sha256","package","track","version_code","unsigned_aab_sha256","artifact_sha256","signed_upload_sha256","release_id","run_id","run_attempt","verified_existing_protected_writer"}
 require(set(a)==expected and type(a["schema"]) is int and a["schema"]==1 and a["source"]==pre["source"] and a["preflight_sha256"]==pre["preflight_sha256"] and a["package"]==PACKAGE and a["track"]==TRACK and a["run_attempt"]==1 and a["verified_existing_protected_writer"] is True,"Artifact not bound to existing closed-Alpha writer")
 require(all(type(a[k]) is int and a[k]>0 for k in ("version_code","release_id","run_id","run_attempt")) and all(exact_sha(a[k],HEX) for k in ("unsigned_aab_sha256","artifact_sha256","signed_upload_sha256")),"Invalid exact artifact/version identity")
 return {"source":a["source"],"preflight_sha256":pre["preflight_sha256"],"alpha_artifact_sha256":sha(artifact_bytes),"version_code":a["version_code"],"signed_upload_sha256":a["signed_upload_sha256"],"package":PACKAGE,"track":TRACK,"store_proof":"pending-after-existing-alpha","publication_authorized":False,"wider_release_authorized":False}

def bind_protected_alpha_commit(pre, candidate, observation, signed_sha, provider_commit):
    """Bind the protected writer's actual accepted commit, never authorize it.

    The caller must already have verified the protected admission candidate,
    retained original artifact (postcandidate.play), signed output via the
    existing verifier, and real publisher.deliver return. This function does
    not accept a store receipt as proof of delivery or grant writer authority.
    """
    require(pre.get("scope")==SCOPE and pre.get("store_proof")=="pending-after-existing-alpha"
            and pre.get("publication_authorized") is False and exact_sha(pre.get("preflight_sha256"),HEX),
            "Expected independent pending-Alpha preflight")
    require(candidate.get("source")==pre["source"]==candidate.get("control_source")
            and candidate.get("delivery_scope")=="ordinary" and candidate.get("android_abi_profile")==PROFILE,
            "Unexpected exact protected ordinary candidate")
    fields=("source","version","build","tag","run_id","release_id","artifact_id","artifact_sha256",
            "unsigned_sha256","public_notes_sha256","bundled_notes_sha256")
    require(all(k in candidate and k in observation and candidate[k]==observation[k] for k in fields)
            and observation.get("scope")=="held-guided-play-unsigned-observation-only"
            and observation.get("abi_profile")==PROFILE and observation.get("run_attempt")==1
            and observation.get("publication_authorized") is False and observation.get("signed") is None,
            "Actual original protected AAB observation differs")
    require(exact_sha(candidate.get("source"),SHA) and all(type(candidate.get(k)) is int and candidate[k]>0 for k in
            ("build","run_id","release_id","artifact_id")) and all(exact_sha(candidate.get(k),HEX) for k in
            ("artifact_sha256","unsigned_sha256","public_notes_sha256","bundled_notes_sha256","localized_release_notes_sha256"))
            and exact_sha(signed_sha,HEX) and signed_sha!=candidate["unsigned_sha256"],
            "Actual original or signed evidence digest absent")
    require(provider_commit.get("package")==PACKAGE and provider_commit.get("track")==TRACK
            and provider_commit.get("version")==candidate["version"] and provider_commit.get("build")==candidate["build"]
            and provider_commit.get("signed_sha256")==signed_sha
            and provider_commit.get("notes_sha256")==candidate["localized_release_notes_sha256"]
            and provider_commit.get("commit_accepted") is True
            and isinstance(provider_commit.get("commit_accepted_at_utc"),str)
            and bool(provider_commit["commit_accepted_at_utc"]), "Existing Alpha actual accepted provider commit differs")
    artifact={"schema":1,"source":pre["source"],"preflight_sha256":pre["preflight_sha256"],
              "package":PACKAGE,"track":TRACK,"version_code":candidate["build"],
              "unsigned_aab_sha256":candidate["unsigned_sha256"],"artifact_sha256":candidate["artifact_sha256"],
              "signed_upload_sha256":signed_sha,"release_id":candidate["release_id"],"run_id":candidate["run_id"],
              "run_attempt":1,"verified_existing_protected_writer":True}
    raw=json.dumps(artifact,sort_keys=True,separators=(",",":")).encode()
    return raw,bind_existing_alpha(pre,raw)

def verify_google_signed(alpha,post_bytes):
 p=decode(post_bytes);expected={"schema","source","alpha_artifact_sha256","version_code","signed_upload_sha256","package","track","google_signed_certificate_sha256","installed_split_receipt_sha256","provider_readback_receipt_sha256","checks"}
 require(set(p)==expected and type(p["schema"]) is int and p["schema"]==1 and alpha["store_proof"]=="pending-after-existing-alpha", "Unexpected store proof shape")
 require(all(p[k]==alpha[k] for k in ("source","alpha_artifact_sha256","version_code","signed_upload_sha256","package","track")) and p["package"]==PACKAGE and p["track"]==TRACK,"Not the exact existing Alpha delivered source, version or artifact")
 digests=[p[k] for k in ("google_signed_certificate_sha256","installed_split_receipt_sha256","provider_readback_receipt_sha256")];require(all(exact_sha(v,HEX) for v in digests) and len(set(digests))==3,"Missing or reused provider/installed evidence")
 require(isinstance(p["checks"],dict) and set(p["checks"])==STORE_CHECKS and all(v is True for v in p["checks"].values()),"Incomplete actual Google-signed installation proof")
 return {**alpha,"store_proof":"verified-existing-alpha","post_delivery_proof_sha256":sha(post_bytes),"publication_authorized":False,"wider_release_authorized":False}

PLAY_WORKFLOW=".github/workflows/guided-android-split-qualification.yml"
PLAY_ARTIFACT="held-guided-android-split-observations-play"
REPO="ocfproject-org/ocf-app"
PLAY_MEMBERS={"qualification-summary.json","package-receipt.json","static-split-receipt.json","play-split-install-receipt.json","play-split-version-receipt.json","play-runtime-receipt.txt"}

def verify_play_shaped_artifact(source,identity,read_metadata,read_archive,read_log=None):
    """Verify original actual static/installed split evidence, never store proof.

    The normal release scope can use the exact Play installation/visual
    observation plus the separate full shared ordinary runtime proof. A
    reviewed supplemental file-picker capture failure is explicitly retained
    as incomplete, not rewritten as a successful Play runtime test.
    """
    fields={"run_id","job_id","artifact_id","artifact_sha256"}
    partial=set(identity)==fields|{"supplemental_ui_capture_failure_sha256"}
    require(exact_sha(source,SHA) and (set(identity)==fields or partial) and all(type(identity[k]) is int and identity[k]>0 for k in ("run_id","job_id","artifact_id")) and exact_sha(identity["artifact_sha256"],HEX),"Exact Play proof identity required")
    run=identity["run_id"];info=read_metadata(f"actions/runs/{run}/attempts/1");conclusion="failure" if partial else "success"
    require((info.get("id"),info.get("run_attempt"),info.get("path"),info.get("event"),info.get("head_sha"),info.get("status"),info.get("conclusion"))==(run,1,PLAY_WORKFLOW,"pull_request",source,"completed",conclusion) and info.get("repository",{}).get("full_name")==REPO and info.get("head_repository",{}).get("full_name")==REPO,"Exact original held triple-ABI workflow differs")
    j=read_metadata(f"actions/runs/{run}/attempts/1/jobs?per_page=100");rows=j["jobs"];expected={"route","package-qa (play)","package-qa (armv7)","package-qa (arm64)","package-qa (x64)"};require(j["total_count"]==len(rows)==len(expected) and {r["name"] for r in rows}==expected and all(r.get("head_sha")==source and r.get("run_id")==run and r.get("run_attempt")==1 and r.get("conclusion")== (conclusion if r["name"]=="package-qa (play)" else "success") for r in rows),"Complete exact triple package jobs required");job=next(r for r in rows if r["name"]=="package-qa (play)");require(job["id"]==identity["job_id"],"Wrong Play runtime job")
    if partial:
        require(read_log is not None and exact_sha(identity["supplemental_ui_capture_failure_sha256"],HEX),"Original reviewed UI capture failure log required")
        steps={r['name']:r['conclusion'] for r in job['steps']};require(steps.get('Actual held unsigned package proof and independent static split matrix')=='success' and steps.get('Fresh scoped PR metadata before Play guest')=='success' and [k for k,v in steps.items() if v=='failure']==['Actual installed offline Play-shaped guided split practice'],"Only supplemental visual practice capture may be incomplete")
        log=read_log(job['id']);require(isinstance(log,bytes) and 0<len(log)<=32<<20 and sha(log)==identity["supplemental_ui_capture_failure_sha256"] and b'node=wait_doc(filename,timeout=8)' in log and b"AssertionError: b'cat: /sdcard/ocf-guided-qa.xml: No such file or directory" in log,"Not the exact reviewed file-picker UI capture failure")
    art=read_metadata(f"actions/artifacts/{identity['artifact_id']}");wf=art.get("workflow_run",{});require(art.get("id")==identity["artifact_id"] and art.get("name")==PLAY_ARTIFACT and art.get("expired") is False and art.get("digest")=="sha256:"+identity["artifact_sha256"] and wf.get("id")==run and wf.get("head_sha")==source and type(art.get("size_in_bytes")) is int and 0<art["size_in_bytes"]<=32<<20,"Original Play artifact not available or wrong scope")
    raw=read_archive(identity["artifact_id"]);require(len(raw)==art["size_in_bytes"] and sha(raw)==identity["artifact_sha256"],"Original Play artifact bytes differ")
    visuals={"ordinary-module-menu.png","detailed-energy-heart.png","detailed-energy-retained.png","detailed-rebal.png","appearance-saved.png","failure-screen.png"}
    members=PLAY_MEMBERS if not partial else PLAY_MEMBERS-{"play-runtime-receipt.txt"}
    with zipfile.ZipFile(io.BytesIO(raw)) as z:
        infos=z.infolist();names={i.filename for i in infos};require(len(names)==len(infos)<=200 and members<=names and sum(i.file_size for i in infos)<=64<<20 and all(not i.filename.startswith('/') and '..' not in pathlib.PurePosixPath(i.filename).parts for i in infos) and z.testzip() is None,"Incomplete or unsafe actual proof archive")
        for name in members:require(0<z.getinfo(name).file_size<=MAX,"Unbounded Play receipt")
        summary=decode(z.read("qualification-summary.json"));require(summary["source"]==source and summary["mode"]=="play" and summary["status"]==conclusion and summary["collection_errors"]==[] and summary["unsigned_package_verified"] is True and summary["synthetic_static_splits_verified"] is True and summary["synthetic_installed_runtime_verified"] is (not partial) and all(summary[k] is False for k in ("physical_runtime_verified","production_signer_verified","store_delivery_verified","publication_authorized")),"Actual held Play package evidence differs")
        for name in members-{"qualification-summary.json"}:require(summary["retained"][name]==sha(z.read(name)),"Retained Play receipt digest differs")
        if partial:
            require(visuals<=names and 'play-runtime-receipt.txt' not in names,"Reviewed partial visual observations absent or overstated")
            for name in visuals:
                img=z.read(name);require(100<len(img)<=4<<20 and img.startswith(b'\x89PNG\r\n\x1a\n') and summary['retained'][name]==sha(img),"Reviewed actual Play native visual observation differs")
        p=decode(z.read("package-receipt.json"));s=decode(z.read("static-split-receipt.json"));i=decode(z.read("play-split-install-receipt.json"));v=decode(z.read("play-split-version-receipt.json"))
        aab=p["unsigned_package_sha256"];require(exact_sha(aab,HEX) and p["source"]==source and p["mode"]=="play" and p["package"]==PACKAGE and p["version_code"]==990022 and p["unsigned_package_verified"] is True and p["direct_installer"] is False,"Wrong actual Play package identity")
        require({k.split('/')[2] for k in p["native_libraries"] if k.startswith('base/lib/')}=={"armeabi-v7a","arm64-v8a","x86_64"},"Triple ABI inventory missing")
        require(s["source"]==source and s["mode"]=="play" and s["unsigned_package_sha256"]==aab and s["synthetic_static_splits_verified"] is True and set(s["checked_cases"])=={f"api{sdk}-{abi}" for sdk in (24,36) for abi in ("armeabi-v7a","arm64-v8a","x86_64")} and set(s["rejected_cases"])=={"api23-arm64-v8a","api23-armeabi-v7a"},"Exact static split matrix missing")
        require(i["unsigned_aab_sha256"]==aab and i["installed_split_bytes_verified"] is True and i["package"]==PACKAGE and i["abi"]=="x86_64" and v["unsigned_aab_sha256"]==aab and v["signer_sha256"]==i["signer_sha256"] and exact_sha(i["signer_sha256"],HEX) and v["verified_before_install"] is True and v["split_count"]==len(v["rows"])==len(i["installed_split_sha256"])>0 and all(r["verified"] is True and exact_sha(r["apk_sha256"],HEX) for r in v["rows"]) and sorted(r["apk_sha256"] for r in v["rows"])==sorted(i["installed_split_sha256"]),"Actual installed split bytes or signer differs")
        if not partial:
            runtime=z.read("play-runtime-receipt.txt").decode();match=re.fullmatch(r"Actual installed disposable API35 x64 Android Play-shaped synthetic split set[.] Native WebView phase pixel delta ([0-9]+[.][0-9]{3})[.] Self-paced visual phase binding and synthetic three-lane shared audio clock tested; no protected recording, speech alignment, physical audio, TV or release claim[.]\n?",runtime);require(match and float(match[1])>1,"Exact actual synthetic Play playback receipt absent")
    return {"source":source,"run_id":run,"job_id":identity["job_id"],"artifact_id":identity["artifact_id"],"artifact_sha256":identity["artifact_sha256"],"unsigned_aab_sha256":aab,"actual_play_shaped_runtime":not partial,"actual_play_shaped_split_install_and_visual_observation":True,"supplemental_play_runtime_complete":not partial,"actual_store_identity_split_runtime":False,"publication_authorized":False}
