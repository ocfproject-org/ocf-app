#!/usr/bin/env python3
"""Bound, GET-only initial iOS/Mac Store readiness observation; never an admission."""
import collections
from datetime import date
from decimal import Decimal, InvalidOperation
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request

P = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("listing", P / "store-listing-sync.py")
listing = importlib.util.module_from_spec(spec)
spec.loader.exec_module(listing)
APP, INFO, VERSIONS = listing.APP, listing.INFO, listing.VERSIONS
LOCALES = listing.LOCALES
MARKETING = "0.1.0"
CANDIDATES = {"IOS": "294", "MAC_OS": "295"}
VERSION_STATES = set("ACCEPTED DEVELOPER_REJECTED IN_REVIEW INVALID_BINARY METADATA_REJECTED PENDING_APPLE_RELEASE PENDING_DEVELOPER_RELEASE PREPARE_FOR_SUBMISSION PROCESSING_FOR_DISTRIBUTION READY_FOR_DISTRIBUTION READY_FOR_REVIEW REJECTED REPLACED_WITH_NEW_VERSION WAITING_FOR_EXPORT_COMPLIANCE WAITING_FOR_REVIEW".split())
ENCRYPTION_STATES = set("CREATED IN_REVIEW APPROVED REJECTED INVALID EXPIRED".split())
REVIEW_STATES = set("READY_FOR_REVIEW WAITING_FOR_REVIEW IN_REVIEW UNRESOLVED_ISSUES CANCELING COMPLETING COMPLETE".split())
PLACEMENT_STATES = set("ASSET_PROCESSING FAILED PARENT_PREPARE_FOR_SUBMISSION PARENT_READY_FOR_REVIEW PARENT_WAITING_FOR_REVIEW PARENT_IN_REVIEW PARENT_APPROVED".split())
# Query fields are the current public Apple OpenAPI 4.6.1 vocabulary.
AGE_FIELDS = "advertising,alcoholTobaccoOrDrugUseOrReferences,contests,datingAndRelationships,gambling,gamblingSimulated,gunsOrOtherWeapons,healthOrWellnessTopics,kidsAgeBand,lootBox,medicalOrTreatmentInformation,messagingAndChat,parentalControls,profanityOrCrudeHumor,ageAssurance,sexualContentGraphicAndNudity,sexualContentOrNudity,sharedLocation,socialMedia,socialMediaAgeRestricted,horrorOrFearThemes,matureOrSuggestiveThemes,unrestrictedWebAccess,userGeneratedContent,violenceCartoonOrFantasy,violenceRealisticProlongedGraphicOrSadistic,violenceRealistic,ageRatingOverride,ageRatingOverrideV2"
BUILD_FIELDS = "version,processingState,buildAudienceType,expired,usesNonExemptEncryption,preReleaseVersion"
def require(ok):
    if not ok:
        raise ValueError("Identity, shape or scope mismatch")
def attrs(row):
    a = row.get("attributes", {})
    require(isinstance(a, dict))
    return a
def enum(v, values):
    return v if isinstance(v, str) and v in values else "UNKNOWN"
def present(v):
    return isinstance(v, str) and bool(v.strip())
def identity(row, typ):
    require(isinstance(row, dict) and row.get("type") == typ)
    i = row.get("id")
    # Provider IDs may be UUIDs, base64 or decimal; never allow separators or
    # raw URLs/path traversal. Dynamic relationship paths are constructed only
    # from the verified parent responses of this bound app.
    require(isinstance(i, str) and re.fullmatch(r"[A-Za-z0-9_=+-]{1,256}", i))
    return urllib.parse.quote(i, safe="")
def rows(data, typ):
    require(isinstance(data, list))
    seen = set()
    for r in data:
        i = identity(r, typ)
        require(i not in seen)
        seen.add(i)
    return data

def allowed_read(path,params):
    fixed={f"/v1/apps/{APP}",*(f"/v1/apps/{APP}/{p}" for p in (
        "appInfos","appStoreVersions","appPriceSchedule","appAvailabilityV2",
        "appEncryptionDeclarations","reviewSubmissions")),
        *(f"/v1/appInfos/{INFO}/{p}" for p in ("primaryCategory","secondaryCategory","ageRatingDeclaration","appInfoLocalizations")),
        *(f"/v1/appStoreVersions/{v}/{p}" for v in VERSIONS.values() for p in ("appStoreVersionLocalizations","appStoreReviewDetail","build"))}
    # Dynamic IDs are drawn only from typed child resources of the exact
    # bound app/versions above, validated by identity() at every call site.
    child=r"[A-Za-z0-9_%=+-]{1,768}"
    dynamic=any(re.fullmatch(p,path) for p in (
        rf"/v1/appPriceSchedules/{child}/manualPrices",
        rf"/v2/appAvailabilities/{child}/territoryAvailabilities",
        rf"/v1/appStoreVersionLocalizations/{child}/placements",
        rf"/v1/builds/{child}/appEncryptionDeclaration"))
    require(isinstance(params,dict) and all(isinstance(k,str) and isinstance(v,str) for k,v in params.items()))
    if path=="/v1/builds":
        require(params.get("filter[app]")==APP and params.get("filter[preReleaseVersion.version]")==MARKETING and params.get("filter[preReleaseVersion.platform]") in VERSIONS)
        require(set(params)=={"filter[app]","filter[preReleaseVersion.version]","filter[preReleaseVersion.platform]","fields[builds]","limit"})
    else:
        require(path in fixed or dynamic)
        require(all(re.fullmatch(r"fields\[[A-Za-z]+\]",k) or k in {"limit","include","filter[placementType]"} for k in params))
        require("filter[placementType]" not in params or params["filter[placementType]"]=="APP_SCREENSHOT")
    return True

class Unavailable(Exception):
    def __init__(self, reason):
        self.reason = reason

class Client:
    def __init__(self, key, kid, issuer):
        self.key, self.kid, self.issuer = key, kid, issuer
        self.opener = urllib.request.build_opener(listing.asc.NoRedirect)
    def get(self, path, params):
        # No external URLs, provider response links, headers from responses,
        # arbitrary method or body can enter this request. Only audit() below
        # constructs paths and query parameters.
        allowed_read(path,params)
        url = listing.asc.HOST + path + "?" + urllib.parse.urlencode(params)
        req = urllib.request.Request(url, method="GET", headers={
            "Authorization": "Bearer " + listing.token(self.key, self.kid, self.issuer),
            "Accept": "application/json"})
        try:
            with self.opener.open(req, timeout=25) as response:
                doc = json.load(response)
        except urllib.error.HTTPError as e:
            raise Unavailable("HTTP_" + str(e.code)) from None
        except (OSError, ValueError):
            raise Unavailable("READ_FAILED") from None
        require(isinstance(doc, dict) and "data" in doc)
        # Never follow a next link or interpret an incomplete collection as empty.
        if doc.get("links", {}).get("next"):
            raise Unavailable("PAGINATED")
        data = doc["data"]
        total = doc.get("meta", {}).get("paging", {}).get("total")
        if isinstance(data, list) and total is not None and total != len(data):
            raise Unavailable("INCOMPLETE_COUNT")
        return doc

def audit(client, manifest):
    report = {"schema": 1, "purpose": "observation only; never submission admission",
              "provider": {}, "platforms": {}, "unknown": {}, "external_gates": [
                  "privacy nutrition labels and third-party data practices require actual App Privacy review",
                  "owner-confirmed content rights and copyright holder",
                  "age-rating answers require ordinary app and reachable catalog content audit",
                  "country restrictions and Account Holder agreements/tax/trader status",
                  "actual signed build identity and native device acceptance",
                  "actual screenshots and exact required asset placements",
                  "review contact authorization, selected build and review/release policy"
              ]}
    unknown = report["unknown"]
    def get(label, path, params):
        try:
            return client.get(path, params)
        except Unavailable as e:
            unknown[label] = e.reason if re.fullmatch(r"(?:HTTP_[0-9]{3}|READ_FAILED|PAGINATED|INCOMPLETE_COUNT)", e.reason) else "READ_FAILED"
            return None
    def one(label, path, fields, typ):
        doc = get(label, path, fields)
        if doc is None:
            return None
        row = doc["data"]
        if row is None:
            return None
        identity(row, typ)
        return row
    def many(label, path, fields, typ):
        doc = get(label, path, {**fields, "limit":"200"})
        return None if doc is None else rows(doc["data"], typ)

    # Hard boundary: no further account queries without exact app identity.
    app = one("app", f"/v1/apps/{APP}", {"fields[apps]":"bundleId,primaryLocale,isOrEverWasMadeForKids,contentRightsDeclaration"}, "apps")
    require(app is not None and app["id"] == APP and attrs(app).get("bundleId") == listing.BUNDLE)
    a = attrs(app)
    report["provider"]["content_rights_declaration"] = enum(a.get("contentRightsDeclaration"), {"DOES_NOT_USE_THIRD_PARTY_CONTENT","USES_THIRD_PARTY_CONTENT"})
    report["provider"]["primary_locale_matches"] = a.get("primaryLocale") == "en-US"
    report["provider"]["made_for_kids"] = a.get("isOrEverWasMadeForKids") if type(a.get("isOrEverWasMadeForKids")) is bool else "UNKNOWN"
    infos = many("app_info",f"/v1/apps/{APP}/appInfos",{"fields[appInfos]":"state,appStoreAgeRating"},"appInfos")
    require(infos is not None and len([r for r in infos if r["id"] == INFO]) == 1)
    versions = many("versions",f"/v1/apps/{APP}/appStoreVersions",{"fields[appStoreVersions]":"platform,versionString,appVersionState,copyright,reviewType,releaseType"},"appStoreVersions")
    require(versions is not None and all(len([v for v in versions if v["id"] == identity_ and attrs(v).get("platform") == platform]) == 1 for platform, identity_ in VERSIONS.items()))
    info = next(r for r in infos if r["id"] == INFO)
    rating = attrs(info).get("appStoreAgeRating")
    report["provider"]["age_rating"] = rating if isinstance(rating,str) and re.fullmatch(r"(?:[A-Z]+_PLUS|UNRATED|ALL|ZERO_ZERO|L)",rating) else "UNKNOWN"
    for name in ("primaryCategory","secondaryCategory"):
        cat = one(name,f"/v1/appInfos/{INFO}/{name}",{"fields[appCategories]":"platforms"},"appCategories")
        # Public category codes only; never trust arbitrary returned strings.
        report["provider"][name] = cat["id"] if cat and re.fullmatch(r"[A-Z][A-Z0-9_-]{1,100}",cat["id"]) else ("PRESENT_OTHER_CODE" if cat else "NOT_VERIFIED")
    age = one("age_declaration",f"/v1/appInfos/{INFO}/ageRatingDeclaration",{"fields[ageRatingDeclarations]":AGE_FIELDS},"ageRatingDeclarations")
    report["provider"]["age_declaration_answer_count"] = sum(v is not None for k,v in attrs(age).items() if k in AGE_FIELDS.split(",")) if age else None

    def check_localizations(parent, kind, path, label):
        result = many(label,path,{f"fields[{kind}]": "locale," + ",".join(sorted(listing.TYPES[kind][2]))},kind)
        if result is None:
            return None, None
        mapped = listing.row_map(result,kind)
        require(mapped.get("en-US",{}).get("id") == listing.EN_IDS[parent])
        matched = sum(l in mapped and all(attrs(mapped[l]).get(k)==v for k,v in listing.desired(manifest,l,kind).items()) for l in LOCALES)
        return matched, mapped

    report["provider"]["exact_shared_localizations"],_ = check_localizations(INFO,"appInfoLocalizations",f"/v1/appInfos/{INFO}/appInfoLocalizations","shared_localizations")
    price = one("price_schedule",f"/v1/apps/{APP}/appPriceSchedule",{"fields[appPriceSchedules]":"baseTerritory"},"appPriceSchedules")
    report["provider"]["price_schedule_present"] = price is not None if "price_schedule" not in unknown else None
    if price:
        pid = identity(price,"appPriceSchedules")
        pricedoc = get("manual_prices",f"/v1/appPriceSchedules/{pid}/manualPrices",{"fields[appPrices]":"startDate,endDate,manual,appPricePoint","include":"appPricePoint","fields[appPricePoints]":"customerPrice","limit":"200"})
        if pricedoc is not None:
            prices = rows(pricedoc["data"],"appPrices")
            point_rows=rows(pricedoc.get("included",[]),"appPricePoints")
            points={identity(r,"appPricePoints"):attrs(r).get("customerPrice") for r in point_rows}
            counts=collections.Counter()
            for price_row in prices:
                pa=attrs(price_row)
                try:
                    today=date.today()
                    start=date.fromisoformat(pa["startDate"]) if pa.get("startDate") else None
                    end=date.fromisoformat(pa["endDate"]) if pa.get("endDate") else None
                    if (start and start>today) or (end and end<=today):
                        counts["not_current"]+=1
                        continue
                    point=price_row.get("relationships",{}).get("appPricePoint",{}).get("data")
                    customer=Decimal(points[identity(point,"appPricePoints")])
                    require(customer.is_finite() and customer>=0)
                    counts["free" if customer==0 else "paid"]+=1
                except (KeyError,TypeError,ValueError,InvalidOperation):
                    counts["unknown"]+=1
            report["provider"]["manual_price_rows"] = len(prices)
            report["provider"]["manual_price_status_counts"] = dict(sorted(counts.items()))
    availability = one("availability",f"/v1/apps/{APP}/appAvailabilityV2",{"fields[appAvailabilities]":"availableInNewTerritories"},"appAvailabilities")
    report["provider"]["availability_present"] = availability is not None if "availability" not in unknown else None
    if availability:
        aid = identity(availability,"appAvailabilities")
        territory = many("territories",f"/v2/appAvailabilities/{aid}/territoryAvailabilities",{"fields[territoryAvailabilities]":"available,contentStatuses"},"territoryAvailabilities")
        if territory is not None:
            statuses = collections.Counter()
            for row in territory:
                for status in attrs(row).get("contentStatuses",[]) or []:
                    # Apple enumerated codes are machine identifiers; preserve
                    # only code-shaped strings, never territory names or bodies.
                    statuses[status if isinstance(status,str) and re.fullmatch(r"[A-Z_]{2,100}",status) else "UNKNOWN"] += 1
            report["provider"]["territory_counts"] = {"total":len(territory),"available":sum(attrs(r).get("available") is True for r in territory),"content_status_counts":dict(sorted(statuses.items()))}

    declarations = many("encryption_declarations",f"/v1/apps/{APP}/appEncryptionDeclarations",{"fields[appEncryptionDeclarations]":"platform,appEncryptionDeclarationState,usesEncryption,exempt,availableOnFrenchStore"},"appEncryptionDeclarations")
    report["provider"]["encryption_declarations"] = None if declarations is None else [{"platform":enum(attrs(d).get("platform"),set(VERSIONS)),"state":enum(attrs(d).get("appEncryptionDeclarationState"),ENCRYPTION_STATES)} for d in declarations]
    review = many("submissions",f"/v1/apps/{APP}/reviewSubmissions",{"fields[reviewSubmissions]":"platform,state"},"reviewSubmissions")
    report["provider"]["review_submissions"] = None if review is None else [{"platform":enum(attrs(d).get("platform"),set(VERSIONS)),"state":enum(attrs(d).get("state"),REVIEW_STATES)} for d in review]

    for platform, vid in VERSIONS.items():
        v = attrs(next(r for r in versions if r["id"] == vid))
        version = v.get("versionString")
        out = report["platforms"][platform] = {
            "draft_version": version if isinstance(version,str) and re.fullmatch(r"[0-9]+(?:\.[0-9]+){0,3}",version) else "UNKNOWN",
            "matches_known_marketing_version": version == MARKETING,
            "state":enum(v.get("appVersionState"),VERSION_STATES),
            "copyright_present":present(v.get("copyright")),
            "review_type":enum(v.get("reviewType"),{"APP_STORE","NOTARIZATION"}),
            "release_type":enum(v.get("releaseType"),{"MANUAL","AFTER_APPROVAL","SCHEDULED"})}
        out["exact_localizations"],mapped = check_localizations(vid,"appStoreVersionLocalizations",f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations",platform+"_localizations")
        if mapped is not None:
            out["screenshot_placement_counts"] = {}
            for lang in sorted(LOCALES & set(mapped)):
                lid = identity(mapped[lang],"appStoreVersionLocalizations")
                placements = many(platform+"_"+lang+"_placements",f"/v1/appStoreVersionLocalizations/{lid}/placements",{"filter[placementType]":"APP_SCREENSHOT","fields[appAssetLibraryPlacements]":"placementType,placementGroup,state,mediaType"},"appAssetLibraryPlacements")
                if placements is not None:
                    require(all(attrs(r).get("placementType") == "APP_SCREENSHOT" for r in placements))
                    out["screenshot_placement_counts"][lang] = {"total":len(placements),"states":dict(collections.Counter(enum(attrs(r).get("state"),PLACEMENT_STATES) for r in placements))}
                else:
                    out["screenshot_placement_counts"][lang] = None
        detail = one(platform+"_review_detail",f"/v1/appStoreVersions/{vid}/appStoreReviewDetail",{"fields[appStoreReviewDetails]":"contactFirstName,contactLastName,contactEmail,contactPhone,demoAccountRequired,notes"},"appStoreReviewDetails")
        # Report only completeness. No names, contact data, notes, or demo credentials.
        if detail:
            d=attrs(detail)
            out["review_contact_complete"] = all(present(d.get(k)) for k in ("contactFirstName","contactLastName","contactEmail","contactPhone"))
            out["review_notes_present"] = present(d.get("notes"))
            out["demo_account_required"] = d.get("demoAccountRequired") if type(d.get("demoAccountRequired")) is bool else "UNKNOWN"
        selected = one(platform+"_selected_build",f"/v1/appStoreVersions/{vid}/build",{"fields[builds]":BUILD_FIELDS},"builds")
        out["selected_build_number"] = safe_build(selected) if selected else None
        candidates = many(platform+"_builds","/v1/builds",{"filter[app]":APP,"filter[preReleaseVersion.version]":MARKETING,"filter[preReleaseVersion.platform]":platform,"fields[builds]":BUILD_FIELDS},"builds")
        if candidates is None:
            out["eligible_builds"] = None
            continue
        out["eligible_builds"] = []
        out["known_candidate"] = None
        # Query filters restrict this collection to the exact app, platform and
        # marketing version. Only the reviewed known candidate gets a dynamic
        # relation read; other results are aggregate eligibility, never selected.
        for b in candidates:
            ba = attrs(b)
            bn = safe_build(b)
            eligible = ba.get("buildAudienceType") == "APP_STORE_ELIGIBLE" and ba.get("processingState") == "VALID" and ba.get("expired") is False
            if eligible and bn != "UNKNOWN":
                out["eligible_builds"].append(bn)
            if bn != CANDIDATES[platform]:
                continue
            require(out["known_candidate"] is None)
            bid=identity(b,"builds")
            enc=one(platform+"_candidate_encryption",f"/v1/builds/{bid}/appEncryptionDeclaration",{"fields[appEncryptionDeclarations]":"platform,appEncryptionDeclarationState"},"appEncryptionDeclarations")
            out["known_candidate"] = {"build":bn,"audience":enum(ba.get("buildAudienceType"),{"APP_STORE_ELIGIBLE","INTERNAL_ONLY"}),"processing":enum(ba.get("processingState"),{"VALID","PROCESSING","FAILED","INVALID"}),"expired":ba.get("expired") if type(ba.get("expired")) is bool else "UNKNOWN","uses_non_exempt_encryption":ba.get("usesNonExemptEncryption") if type(ba.get("usesNonExemptEncryption")) is bool else "UNKNOWN","linked_declaration":enum(attrs(enc).get("appEncryptionDeclarationState"),ENCRYPTION_STATES) if enc else "NOT_VERIFIED"}
    return report

def safe_build(b):
    v=attrs(b).get("version")
    return v if isinstance(v,str) and re.fullmatch(r"[0-9]+(?:\.[0-9]+){0,2}",v) else "UNKNOWN"

def validate_context(env):
    needed={"GITHUB_REPOSITORY":"ocfproject-org/ocf-app","GITHUB_REF":"refs/heads/main","GITHUB_REF_PROTECTED":"true","GITHUB_EVENT_NAME":"workflow_dispatch","GITHUB_RUN_ATTEMPT":"1","GITHUB_WORKFLOW_REF":"ocfproject-org/ocf-app/.github/workflows/apple-public-store-readiness.yml@refs/heads/main"}
    require(all(env.get(k)==v for k,v in needed.items()) and re.fullmatch(r"[0-9a-f]{40}",env.get("GITHUB_SHA","")) and env.get("GITHUB_SHA")==env.get("OCF_REVIEWED_READINESS_SHA"))

def main():
    validate_context(os.environ)
    pem=os.environ.pop("APPLE_LISTING_API_PRIVATE_KEY").strip()
    kid=os.environ.pop("APPLE_LISTING_API_KEY_ID")
    issuer=os.environ.pop("APPLE_LISTING_API_ISSUER_ID")
    require(pem.startswith("-----BEGIN PRIVATE KEY-----") and pem.endswith("-----END PRIVATE KEY-----"))
    with tempfile.TemporaryDirectory(prefix="ocf-readiness-") as temp:
        key=Path(temp)/"audit.p8"
        with os.fdopen(os.open(key,os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600),"w") as f:
            f.write(pem+"\n")
        del pem
        report=audit(Client(key,kid,issuer),listing.load_manifest())
    print("APPLE_PUBLIC_STORE_READINESS_OBSERVED_NO_MUTATIONS")
    print(json.dumps(report,sort_keys=True,ensure_ascii=True))

if __name__ == "__main__":
    try:
        main()
    except (KeyError,ValueError,OSError,TypeError,AttributeError,subprocess.CalledProcessError):
        print("Readiness audit stopped: exact identity, access, response shape or setup not verified",file=sys.stderr)
        sys.exit(1)
