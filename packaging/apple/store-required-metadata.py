#!/usr/bin/env python3
"""Reconcile only the exact existing OCF review drafts; never attach builds or submit."""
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
import urllib.request
from copy import deepcopy

P = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("existing_listing", P / "store-listing-sync.py")
existing = importlib.util.module_from_spec(spec)
spec.loader.exec_module(existing)
require = existing.require
APP, INFO, BUNDLE = existing.APP, existing.INFO, existing.BUNDLE
VERSIONS = {**existing.VERSIONS, "TV_OS": "742ab417-19ce-463b-8fd1-069cda6a2c50"}
REVIEWS = dict(zip(VERSIONS.values(), ["a99d0551-72e0-40e6-a8e9-be0081a4746a", "437b6ad5-80ff-48fa-971f-d90058e0c1e0", "9605b3f3-8032-424f-8370-da7fc1f325b6"]))
SCOPES = {"category", "ratings", "tv-draft", "review-contact", "rights", "copyright"}
COPYRIGHT = {"copyright": "2026 Open Consciousness Functions contributors"}
CATEGORY = {"type": "appCategories", "id": "HEALTH_AND_FITNESS"}
RIGHTS = {"contentRightsDeclaration": "USES_THIRD_PARTY_CONTENT"}
FREQUENCY = dict.fromkeys(("alcoholTobaccoOrDrugUseOrReferences", "contests", "gamblingSimulated", "gunsOrOtherWeapons", "medicalOrTreatmentInformation", "profanityOrCrudeHumor", "sexualContentGraphicAndNudity", "sexualContentOrNudity", "horrorOrFearThemes", "matureOrSuggestiveThemes", "violenceCartoonOrFantasy", "violenceRealisticProlongedGraphicOrSadistic", "violenceRealistic"), "NONE")
FREQUENCY.update(alcoholTobaccoOrDrugUseOrReferences="INFREQUENT", medicalOrTreatmentInformation="FREQUENT", sexualContentOrNudity="INFREQUENT", matureOrSuggestiveThemes="INFREQUENT")
RATINGS = {**dict.fromkeys(("advertising", "datingAndRelationships", "gambling", "lootBox", "messagingAndChat", "parentalControls", "ageAssurance", "sharedLocation", "socialMedia", "socialMediaAgeRestricted", "unrestrictedWebAccess", "userGeneratedContent"), False), "healthOrWellnessTopics": True, **FREQUENCY}
# Apple documents deprecated frequency enums:
# https://developer.apple.com/documentation/appstoreconnectapi/age-ratings
# Only the four reviewed frequency readings are canonicalized; outbound
# enums, overrides, booleans and all other fields remain exact.
RATING_READBACK_ALIASES = {
    "alcoholTobaccoOrDrugUseOrReferences": ("INFREQUENT_OR_MILD","INFREQUENT"),
    "sexualContentOrNudity": ("INFREQUENT_OR_MILD","INFREQUENT"),
    "matureOrSuggestiveThemes": ("INFREQUENT_OR_MILD","INFREQUENT"),
    "medicalOrTreatmentInformation": ("FREQUENT_OR_INTENSE","FREQUENT"),
}
CONTACT_KEYS = {"contactFirstName", "contactLastName", "contactPhone", "contactEmail"}
TV_FIELDS = {"description", "keywords", "promotionalText"}
PRIVACY_FIELDS = {"privacyPolicyText"}
LOC = existing.LOCALES
V = "/v1"
APP_PATH = f"{V}/apps/{APP}"
INFO_PATH = f"{V}/appInfos/{INFO}"
AGE_PATH = INFO_PATH + "/ageRatingDeclaration"
AGE_ID = "d8705a1f-8f6c-483d-acf5-a1704fe4ce1b"
CAT_PATH = f"{V}/appCategories/HEALTH_AND_FITNESS"
LOCALIZATIONS = {INFO_PATH + "/appInfoLocalizations", *(f"{V}/appStoreVersions/{v}/appStoreVersionLocalizations" for v in VERSIONS.values())}
REVIEW_PATHS = {f"{V}/appStoreVersions/{v}/appStoreReviewDetail": r for v, r in REVIEWS.items()}
VERSION_PATHS = {f"{V}/appStoreVersions/{vid}" for vid in VERSIONS.values()}
BUILD_PATHS = {path+"/relationships/build" for path in VERSION_PATHS}
GETS = {APP_PATH, APP_PATH+"/appInfos", APP_PATH+"/appStoreVersions", AGE_PATH, CAT_PATH, INFO_PATH+"/relationships/primaryCategory", *LOCALIZATIONS, *REVIEW_PATHS, *VERSION_PATHS, *BUILD_PATHS}
COLLECTIONS = {APP_PATH+"/appInfos", APP_PATH+"/appStoreVersions", *LOCALIZATIONS}


def manifest():
    doc = json.loads((P.parents[1] / "docs/store-listings/apple-required-review-draft.json").read_text())
    require(set(doc) == LOC, "Unexpected locales")
    for row in doc.values():
        require(set(row) == TV_FIELDS | PRIVACY_FIELDS, "Unexpected copy field")
        require(all(isinstance(row[k], str) and 0 < len(row[k]) <= n for k, n in {"description":4000, "promotionalText":170, "keywords":100, "privacyPolicyText":4000}.items()), "Copy outside field limits")
        require(len(row["keywords"].encode()) <= 100, "Keyword byte limit")
    return doc


def identity(row, kind, id=None):
    require(isinstance(row, dict) and row.get("type") == kind and isinstance(row.get("id"), str) and (row["id"] == id if id else re.fullmatch(existing.UUID,row["id"])), "Unexpected resource identity")
    require(isinstance(row.get("attributes"),dict), "Missing attributes")
    return row["attributes"]


def exact_row(rows, kind, id):
    require(isinstance(rows,list) and len(rows) == 1, "Unexpected resource collection")
    identity(rows[0],kind,id)
    return rows[0]


def guard(client):
    app=client.request("GET",APP_PATH)
    a=identity(app,"apps",APP)
    require(a.get("bundleId")==BUNDLE and a.get("isOrEverWasMadeForKids") in (False,None), "Wrong app or kids status")
    infos=client.request("GET",APP_PATH+"/appInfos")
    info=identity(exact_row(infos,"appInfos",INFO),"appInfos",INFO)
    require((info.get("state") or info.get("appStoreState"))=="PREPARE_FOR_SUBMISSION","Shared draft no longer editable")
    versions=client.request("GET",APP_PATH+"/appStoreVersions")
    require(isinstance(versions,list) and len(versions)==3,"Unexpected versions")
    for platform,vid in VERSIONS.items():
        rows=[r for r in versions if r.get("attributes",{}).get("platform")==platform]
        va=identity(exact_row(rows,"appStoreVersions",vid),"appStoreVersions",vid)
        require(va.get("versionString")=="1.0" and (va.get("appVersionState") or va.get("appStoreState"))=="PREPARE_FOR_SUBMISSION","Platform draft no longer editable")
    return a


def allowed(method,path,payload,approved):
    if method=="GET":
        require(path in GETS and payload is None,"Unapproved read")
        return
    require(method=="PATCH" and path in approved and payload==approved[path], "Unapproved exact write")
    require(isinstance(payload,dict) and set(payload)=={"data"}, "Invalid payload")
    data=payload["data"]
    kind=data.get("type")
    if path==INFO_PATH:
        require(data=={"type":"appInfos","id":INFO,"relationships":{"primaryCategory":{"data":CATEGORY}}},"Unapproved category payload")
        return
    fields={"apps":set(RIGHTS),"ageRatingDeclarations":set(RATINGS),"appStoreReviewDetails":CONTACT_KEYS,
            "appInfoLocalizations":PRIVACY_FIELDS,"appStoreVersionLocalizations":TV_FIELDS,"appStoreVersions":set(COPYRIGHT)}
    require(kind in fields and set(data)=={"type","id","attributes"} and isinstance(data.get("attributes"),dict)
            and 0<len(data["attributes"]) and set(data["attributes"])<=fields[kind],"Unapproved attribute payload")
    rid=data["id"]
    require(path==f"{V}/{kind}/{rid}" and (rid==APP if kind=="apps" else re.fullmatch(existing.UUID,rid)), "Unapproved resource path")
    if kind=="appStoreVersions":
        require(rid in VERSIONS.values() and data["attributes"]==COPYRIGHT,"Unapproved copyright identity or value")
    if kind=="appStoreReviewDetails":
        require(rid in REVIEWS.values(),"Unapproved review identity")
    if kind=="apps":
        require(data["attributes"]==RIGHTS,"Unapproved rights value")
    if kind=="ageRatingDeclarations":
        require(rid==AGE_ID,"Unapproved age declaration identity")
        require(all(RATINGS[k]==v for k,v in data["attributes"].items()),"Unapproved rating value")


class Client:
    def __init__(self,key,kid,issuer):
        self.key,self.kid,self.issuer=key,kid,issuer
        self.approved={}
        self.opener=urllib.request.build_opener(existing.asc.NoRedirect)
    def request(self,method,path,payload=None):
        allowed(method,path,payload,self.approved)
        url=existing.asc.HOST+path+("?limit=200" if path in COLLECTIONS else "")
        req=urllib.request.Request(url,method=method,data=json.dumps(payload,ensure_ascii=False).encode() if payload is not None else None,headers={"Authorization":"Bearer "+existing.token(self.key,self.kid,self.issuer),"Accept":"application/json","Content-Type":"application/json"})
        try:
            with self.opener.open(req,timeout=25) as response:
                doc=json.load(response)
        except urllib.error.HTTPError as e:
            raise ValueError(f"Apple metadata HTTP {e.code}; reconcile before any new write") from None
        require(isinstance(doc,dict) and "data" in doc and not doc.get("links",{}).get("next"),"Incomplete response")
        return doc["data"]


# Only GETs following a confirmed, exact PATCH may be polled. The final
# readback must still agree exactly, including untouched target values.
READBACK_DELAYS = (0, 2, 4, 8, 12)


def record_state(state,path,value):
    if state is not None:
        require(path not in state,"Duplicate state target")
        state[path]=deepcopy(value)


def attr_delta(row,kind,targets,pre=None,*,state=None):
    a=identity(row,kind,APP if kind=="apps" else None)
    pre=pre or {}
    require(set(targets)<=set(a),"Missing target attributes")
    for k,v in targets.items():
        require(a[k] == v or a[k] in pre.get(k,(None,"")),"Unexpected nonempty target; no overwrite")
    path=f"{V}/{kind}/{row['id']}"
    record_state(state,path,{k:a[k] for k in targets})
    delta={k:v for k,v in targets.items() if a[k]!=v}
    if not delta:
        return None
    return path,{"data":{"type":kind,"id":row["id"],"attributes":delta}}


def plan(client,scope,doc,contact=None,owner=False,*,state=None):
    a=guard(client)
    changes=[]
    def add(change):
        if change: changes.append(change)
    if scope=="category":
        current=client.request("GET",INFO_PATH+"/relationships/primaryCategory")
        cat=client.request("GET",CAT_PATH)
        ca=identity(cat,"appCategories",CATEGORY["id"])
        require(set(ca.get("platforms",[])) >= set(VERSIONS),"Category unavailable on an intended platform")
        require(current is None or (current.get("id")==CATEGORY["id"] and current.get("type")==CATEGORY["type"]),"Existing category differs")
        record_state(state,INFO_PATH,current)
        if current is None:
            add((INFO_PATH,{"data":{"type":"appInfos","id":INFO,"relationships":{"primaryCategory":{"data":CATEGORY}}}}))
    elif scope=="ratings":
        row=client.request("GET",AGE_PATH)
        ra=identity(row,"ageRatingDeclarations",AGE_ID)
        require(ra.get("ageRatingOverrideV2")=="NONE" and ra.get("kidsAgeBand") is None and ra.get("ageRatingOverride") in ("NONE",None) and ra.get("koreaAgeRatingOverride") in ("NONE",None),"Unexpected rating override or kids band")
        # Only normalize the documented legacy readback for these four
        # exact target values; actual changes still use current enum names.
        normalized=deepcopy(row)
        for field,(legacy,current) in RATING_READBACK_ALIASES.items():
            if ra.get(field)==legacy:
                normalized["attributes"][field]=current
        add(attr_delta(normalized,"ageRatingDeclarations",RATINGS,{k:(None,) for k in RATINGS},state=state))
    elif scope=="copyright":
        require(owner,"Explicit copyright approval required")
        for platform,vid in VERSIONS.items():
            path=f"{V}/appStoreVersions/{vid}"
            row=client.request("GET",path)
            va=identity(row,"appStoreVersions",vid)
            require(va.get("platform")==platform and va.get("versionString")=="1.0"
                    and (va.get("appVersionState") or va.get("appStoreState"))=="PREPARE_FOR_SUBMISSION"
                    and "releaseType" in va,"Wrong or changed copyright draft version")
            build=client.request("GET",path+"/relationships/build")
            require(build is None or (isinstance(build,dict) and set(build)=={"id","type"}
                    and build["type"]=="builds" and isinstance(build["id"],str)
                    and re.fullmatch(existing.UUID,build["id"])),"Unexpected build relationship")
            record_state(state,path+"/relationships/build",build)
            record_state(state,path+"/version-identity",{k:va.get(k) for k in ("platform","versionString","appVersionState","appStoreState","releaseType")})
            add(attr_delta(row,"appStoreVersions",COPYRIGHT,state=state))
    elif scope=="rights":
        require(owner,"Explicit rights approval required")
        add(attr_delta({"type":"apps","id":APP,"attributes":a},"apps",RIGHTS,state=state))
    elif scope=="review-contact":
        require(owner and isinstance(contact,dict) and set(contact)==CONTACT_KEYS,"Explicit contact authorization required")
        require(re.fullmatch(r"\+[1-9][0-9]{7,14}",contact["contactPhone"]),"Phone must be country-coded E.164")
        for parent,rid in REVIEW_PATHS.items():
            row=client.request("GET",parent)
            identity(row,"appStoreReviewDetails",rid)
            add(attr_delta(row,"appStoreReviewDetails",contact,state=state))
    elif scope=="tv-draft":
        initial=existing.load_manifest()
        groups={parent:existing.row_map(client.request("GET",path),kind) for parent,kind,path in existing.listing_groups()}
        tv=existing.row_map(client.request("GET",f"{V}/appStoreVersions/{VERSIONS['TV_OS']}/appStoreVersionLocalizations"),"appStoreVersionLocalizations")
        require(set(tv)==LOC and all(set(g)==LOC for g in groups.values()),"Unexpected locale set")
        all_ids=[r["id"] for group in [*groups.values(),tv] for r in group.values()]
        require(len(set(all_ids))==len(all_ids),"Duplicate localization identity")
        for p,group in groups.items():
            require(group["en-US"]["id"]==existing.EN_IDS[p],"Changed English identity")
            for lang,row in sorted(group.items()):
                kind="appInfoLocalizations" if p==INFO else "appStoreVersionLocalizations"
                before=existing.desired(initial,lang,kind)
                require(all(row["attributes"].get(k)==v for k,v in before.items()),"Common or iOS/Mac source draft differs")
        for lang in sorted(LOC):
            row=tv[lang]
            before=existing.desired(initial,lang,"appStoreVersionLocalizations")
            require(all(row["attributes"].get(k)==before[k] for k in ("marketingUrl","supportUrl")),"Inherited TV URL differs")
            add(attr_delta(row,"appStoreVersionLocalizations",{k:doc[lang][k] for k in TV_FIELDS},{"keywords":(before["keywords"],),"promotionalText":(before["promotionalText"],)},state=state))
            add(attr_delta(groups[INFO][lang],"appInfoLocalizations",{"privacyPolicyText":doc[lang]["privacyPolicyText"]},state=state))
    else:
        raise ValueError("Unknown scope")
    require(len(dict(changes))==len(changes),"Duplicate write target")
    return dict(changes)


def sync(client,scope,doc,apply=False,contact=None,owner=False,*,sleeper=None):
    sleeper=sleeper or time.sleep
    def read():
        state={}
        changes=plan(client,scope,doc,contact,owner,state=state)
        return changes,state
    planned,current_state=read()
    if not apply:
        return len(planned)
    remaining=deepcopy(planned)
    while remaining:
        # Compare exact observed target values as well as the remaining plan.
        # A blank-to-blank change may leave an identical delta but is not an
        # identical prestate.
        require(read()==(remaining,current_state),"Prestate changed; stop and reconcile")
        path,payload=next(iter(remaining.items()))
        expected_state=deepcopy(current_state)
        data=payload["data"]
        if "attributes" in data:
            expected_state[path].update(data["attributes"])
        else:
            require(path==INFO_PATH,"Unexpected relationship write")
            expected_state[path]=deepcopy(data["relationships"]["primaryCategory"]["data"])
        expected_remaining=deepcopy(remaining)
        del expected_remaining[path]
        old=(remaining,current_state)
        expected=(expected_remaining,expected_state)
        client.approved={path:payload}
        try:
            response=client.request("PATCH",path,payload)
            require(isinstance(response,dict) and response.get("type")==data["type"]
                    and response.get("id")==data["id"],"PATCH acceptance identity uncertain; stop and reconcile")
        finally:
            client.approved={}
        # Never repeat PATCH. All reads re-run full identity and scope guards;
        # a denied, ambiguous, missing or partially changed response is not
        # treated as eventual consistency.
        for delay in READBACK_DELAYS:
            if delay:
                sleeper(delay)
            observed=read()
            if observed==expected:
                break
            require(observed==old,"Unexpected readback change; stop and reconcile without retry")
        else:
            raise ValueError("Accepted PATCH readback timed out; reconcile without retry")
        remaining,current_state=expected
    require(read()==({},current_state),"Metadata incomplete or changed")
    return len(planned)


def main():
    doc=manifest()
    if sys.argv==[sys.argv[0],"validate"]:
        print("REQUIRED_DRAFT_MANIFEST_VALIDATED_NO_API")
        return
    require(len(sys.argv)==3 and sys.argv[1] in {"plan","apply"} and sys.argv[2] in SCOPES,"Invalid operation")
    env=os.environ
    required={"GITHUB_REPOSITORY":"ocfproject-org/ocf-app","GITHUB_REF":"refs/heads/main","GITHUB_REF_PROTECTED":"true","GITHUB_EVENT_NAME":"workflow_dispatch","GITHUB_RUN_ATTEMPT":"1","GITHUB_WORKFLOW_REF":"ocfproject-org/ocf-app/.github/workflows/apple-store-required-metadata.yml@refs/heads/main"}
    require(all(env.get(k)==v for k,v in required.items()) and re.fullmatch(r"[0-9a-f]{40}",env.get("GITHUB_SHA","")) and env.get("GITHUB_SHA")==env.get("OCF_REVIEWED_LISTING_SHA"),"Unapproved workflow context")
    owner=env.get("OCF_OWNER_CONFIRMED")=="true"
    scope=sys.argv[2]
    phone=env.pop("APPLE_REVIEW_CONTACT_PHONE","")
    contact={"contactFirstName":"Michael","contactLastName":"Ramsey","contactEmail":"ocf-app@ocfproject.org","contactPhone":phone} if scope=="review-contact" else None
    if scope in {"rights","review-contact","copyright"}:
        require(owner,"Explicit authorization required")
    if contact:
        require(re.fullmatch(r"\+[1-9][0-9]{7,14}",phone),"Invalid contact secret")
    pem=env.pop("APPLE_LISTING_API_PRIVATE_KEY")
    kid=env.pop("APPLE_LISTING_API_KEY_ID")
    issuer=env.pop("APPLE_LISTING_API_ISSUER_ID")
    require(pem.strip().startswith("-----BEGIN PRIVATE KEY-----") and pem.strip().endswith("-----END PRIVATE KEY-----"),"Invalid PEM")
    with tempfile.TemporaryDirectory(prefix="ocf-required-listing-key-") as temp:
        key=Path(temp)/"listing.p8"
        with os.fdopen(os.open(key,os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600),"w") as f:
            f.write(pem.strip()+"\n")
        del pem
        count=sync(Client(key,kid,issuer),scope,doc,sys.argv[1]=="apply",contact,owner)
    print(f"APPLE_REQUIRED_METADATA_{sys.argv[1].upper()}_VERIFIED: {scope}, {count} metadata writes planned; no submission")


if __name__=="__main__":
    try: main()
    except Exception as error:
        # Only our fixed-text ValueErrors are emitted. JSON errors, remote bodies,
        # subprocess exceptions and all contact or key values remain redacted.
        print(str(error) if type(error) is ValueError else "Required metadata stopped; reconcile before retry.",file=sys.stderr)
        sys.exit(1)
