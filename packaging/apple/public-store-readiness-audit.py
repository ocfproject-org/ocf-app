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
AGE_BOOLEAN_FIELDS = set("advertising datingAndRelationships gambling healthOrWellnessTopics lootBox messagingAndChat parentalControls ageAssurance sharedLocation socialMedia socialMediaAgeRestricted unrestrictedWebAccess userGeneratedContent".split())
AGE_FREQUENCY_FIELDS = set("alcoholTobaccoOrDrugUseOrReferences contests gamblingSimulated gunsOrOtherWeapons medicalOrTreatmentInformation profanityOrCrudeHumor sexualContentGraphicAndNudity sexualContentOrNudity horrorOrFearThemes matureOrSuggestiveThemes violenceCartoonOrFantasy violenceRealisticProlongedGraphicOrSadistic violenceRealistic".split())
AGE_QUESTION_FIELDS = AGE_BOOLEAN_FIELDS | AGE_FREQUENCY_FIELDS
AGE_FREQUENCIES = {"NONE","INFREQUENT_OR_MILD","FREQUENT_OR_INTENSE","INFREQUENT","FREQUENT"}
# Optional age-category/override attributes are NOT questionnaire answers.
AGE_OVERRIDE_FIELDS = {"kidsAgeBand","ageRatingOverride","ageRatingOverrideV2"}
AGE_FIELDS = ",".join(sorted(AGE_QUESTION_FIELDS | AGE_OVERRIDE_FIELDS))
ENCRYPTION_FIELDS = "platform,appEncryptionDeclarationState,usesEncryption,exempt,availableOnFrenchStore"
PRICE_FIELDS = "startDate,endDate,manual,appPricePoint"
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
    fixed={f"/v1/apps/{APP}",f"/v1/appInfos/{INFO}",*(f"/v1/apps/{APP}/{p}" for p in (
        "appInfos","appStoreVersions","appPriceSchedule","appAvailabilityV2",
        "appEncryptionDeclarations","reviewSubmissions")),
        *(f"/v1/apps/{APP}/relationships/{p}" for p in ("appAvailabilityV2","appPriceSchedule")),
        *(f"/v1/appInfos/{INFO}/{p}" for p in ("primaryCategory","secondaryCategory","ageRatingDeclaration","appInfoLocalizations")),
        *(f"/v1/appInfos/{INFO}/relationships/{p}" for p in ("primaryCategory","secondaryCategory","ageRatingDeclaration")),
        *(f"/v1/appStoreVersions/{v}/{p}" for v in VERSIONS.values() for p in ("appStoreVersionLocalizations","appStoreReviewDetail","build"))}
    # Dynamic IDs are drawn only from typed child resources of the exact
    # bound app/versions above, validated by identity() at every call site.
    child=r"(?:[A-Za-z0-9_-]|%2B|%3D){1,256}"
    dynamic=any(re.fullmatch(p,path) for p in (
        rf"/v1/appPriceSchedules/{child}(?:/(?:relationships/)?(?:manualPrices|automaticPrices))?",
        rf"/v2/appAvailabilities/{child}(?:/territoryAvailabilities)?",
        rf"/v1/appStoreVersionLocalizations/{child}/placements",
        rf"/v1/builds/{child}/(?:relationships/)?appEncryptionDeclaration",
        rf"/v1/appEncryptionDeclarations/{child}(?:/app)?",
        rf"/v3/appPricePoints/{child}"))
    require(isinstance(params,dict) and all(isinstance(k,str) and isinstance(v,str) for k,v in params.items()))
    if path=="/v1/builds":
        require(params.get("filter[app]")==APP and params.get("filter[preReleaseVersion.version]")==MARKETING and params.get("filter[preReleaseVersion.platform]") in VERSIONS)
        require(set(params)=={"filter[app]","filter[preReleaseVersion.version]","filter[preReleaseVersion.platform]","fields[builds]","limit"})
    elif path=="/v1/appEncryptionDeclarations":
        require(params.get("filter[app]")==APP and set(params)=={"filter[app]","fields[appEncryptionDeclarations]","limit"})
    else:
        require(path in fixed or dynamic)
        require(all(re.fullmatch(r"(?:fields|limit)\[[A-Za-z]+\]",k) or k in {"limit","include","filter[placementType]"} for k in params))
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

    def related_single(label, parent_path, relation, typ, fields, resource_path=None):
        """Try a documented relationship only after an explicit null or 404.

        Keep every direct-route error in unknown; a successful independent 200
        resource/linkage read supplies separate evidence, not a 404 inference.
        A 403 or other denied/incomplete read never invokes an alternate route.
        """
        direct = get(label, f"{parent_path}/{relation}", fields)
        if direct is not None and direct["data"] is not None:
            row=direct["data"]
            identity(row,typ)
            return row,"DIRECT_RESOURCE"
        if direct is None and unknown.get(label)!="HTTP_404":
            return None,"UNKNOWN"
        linked = get(label+"_relationship",f"{parent_path}/relationships/{relation}",{})
        if linked is None:
            return None,"UNKNOWN"
        row=linked["data"]
        if row is None:
            return None,"RELATIONSHIP_EXPLICIT_NULL"
        rid=identity(row,typ)
        if resource_path is None:
            return row,"RELATIONSHIP_IDENTIFIER"
        details=one(label+"_resource",resource_path.format(id=rid),fields,typ)
        if details is None:
            return row,"RELATIONSHIP_IDENTIFIER_RESOURCE_UNKNOWN"
        require(identity(details,typ)==rid)
        return details,"RELATIONSHIP_RESOURCE"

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
        cat,observation = related_single(name,f"/v1/appInfos/{INFO}",name,"appCategories",{"fields[appCategories]":"platforms"})
        report["provider"][name+"_observation"]=observation
        # Public category codes only; never trust arbitrary returned strings.
        report["provider"][name] = cat["id"] if cat and re.fullmatch(r"[A-Z][A-Z0-9_-]{1,100}",cat["id"]) else ("PRESENT_OTHER_CODE" if cat else ("UNASSIGNED_CONFIRMED" if observation=="RELATIONSHIP_EXPLICIT_NULL" else "NOT_VERIFIED"))
    age,age_observation = related_single("age_declaration",f"/v1/appInfos/{INFO}","ageRatingDeclaration","ageRatingDeclarations",{"fields[ageRatingDeclarations]":AGE_FIELDS})
    # Apple does not document GET /v1/ageRatingDeclarations/{id}; use
    # the parent AppInfo include with the exact observed relationship ID.
    if age is not None and age_observation=="RELATIONSHIP_IDENTIFIER":
        included=get("age_declaration_included",f"/v1/appInfos/{INFO}",{"fields[appInfos]":"ageRatingDeclaration","include":"ageRatingDeclaration","fields[ageRatingDeclarations]":AGE_FIELDS})
        if included is not None:
            require(identity(included["data"],"appInfos")==INFO)
            candidates=rows(included.get("included",[]),"ageRatingDeclarations")
            if len(candidates)==1 and identity(candidates[0],"ageRatingDeclarations")==identity(age,"ageRatingDeclarations"):
                age=candidates[0]
                age_observation="RELATIONSHIP_RESOURCE"
            else:
                unknown["age_declaration_included"]="RELATIONSHIP_NOT_VERIFIED"
    report["provider"]["age_declaration_observation"]=age_observation
    report["provider"]["age_question_field_count"]=len(AGE_QUESTION_FIELDS)
    # Apple describes this under-13 control as part of social media; the
    # provider/UI may omit it conditionally. Do not treat any optional
    # missing field as an answered false or use totals to invent a rating.
    report["provider"]["age_question_conditional_fields"]=["socialMediaAgeRestricted"]
    if age is not None and age_observation in {"DIRECT_RESOURCE","RELATIONSHIP_RESOURCE"}:
        answer=attrs(age)
        answered={k for k in AGE_BOOLEAN_FIELDS if type(answer.get(k)) is bool} | {k for k in AGE_FREQUENCY_FIELDS if enum(answer.get(k),AGE_FREQUENCIES)!="UNKNOWN"}
        report["provider"]["age_declaration_answer_count"] = len(answered)
        report["provider"]["age_questions_unanswered_or_invalid"]=sorted(AGE_QUESTION_FIELDS-answered)
        report["provider"]["age_override_fields_present"]=sorted(k for k in AGE_OVERRIDE_FIELDS if answer.get(k) is not None)
    else:
        report["provider"]["age_declaration_answer_count"] = None
        report["provider"]["age_questions_unanswered_or_invalid"]=None

    def check_localizations(parent, kind, path, label):
        result = many(label,path,{f"fields[{kind}]": "locale," + ",".join(sorted(listing.TYPES[kind][2]))},kind)
        if result is None:
            return None, None
        mapped = listing.row_map(result,kind)
        require(mapped.get("en-US",{}).get("id") == listing.EN_IDS[parent])
        matched = sum(l in mapped and all(attrs(mapped[l]).get(k)==v for k,v in listing.desired(manifest,l,kind).items()) for l in LOCALES)
        return matched, mapped

    report["provider"]["exact_shared_localizations"],_ = check_localizations(INFO,"appInfoLocalizations",f"/v1/appInfos/{INFO}/appInfoLocalizations","shared_localizations")
    price, price_observation = related_single("price_schedule",f"/v1/apps/{APP}","appPriceSchedule","appPriceSchedules",{"fields[appPriceSchedules]":"baseTerritory"},"/v1/appPriceSchedules/{id}")
    report["provider"]["price_schedule_observation"]=price_observation
    report["provider"]["price_schedule_present"] = True if price else (False if price_observation=="RELATIONSHIP_EXPLICIT_NULL" else None)
    if price:
        pid = identity(price,"appPriceSchedules")
        def read_prices(kind):
            label=kind+"_prices"
            path=f"/v1/appPriceSchedules/{pid}"
            direct=get(label,f"{path}/{kind}Prices",{"fields[appPrices]":PRICE_FIELDS,"include":"appPricePoint","fields[appPricePoints]":"customerPrice","limit":"200"})
            if direct is not None:
                prices=rows(direct["data"],"appPrices")
                points={identity(r,"appPricePoints"):attrs(r).get("customerPrice") for r in rows(direct.get("included",[]),"appPricePoints")}
                observation="DIRECT_RESOURCE_COLLECTION"
            elif unknown.get(label)=="HTTP_404":
                # Explicit relationship read can prove identifier count, but
                # never price value. Fetch a documented parent-resource include
                # for bounded pricing rows; independently match exact linkage.
                link=get(label+"_relationship",f"{path}/relationships/{kind}Prices",{"limit":"200"})
                if link is None:
                    return None,"UNKNOWN",None
                linked=rows(link["data"],"appPrices")
                if not linked:
                    return 0,"RELATIONSHIP_EXPLICIT_EMPTY",{}
                schedule=get(label+"_included",path,{"fields[appPriceSchedules]":kind+"Prices","fields[appPrices]":PRICE_FIELDS,"include":kind+"Prices",f"limit[{kind}Prices]":"50"})
                if schedule is None:
                    return len(linked),"RELATIONSHIP_IDENTIFIER_COUNT",None
                parent=schedule["data"]
                require(identity(parent,"appPriceSchedules")==pid)
                included=rows(schedule.get("included",[]),"appPrices")
                exact={identity(r,"appPrices") for r in linked}
                observed={identity(r,"appPrices") for r in included}
                # Not enough evidence if Apple truncated or expanded this
                # relationship. Do not treat included subset as full prices.
                if exact!=observed:
                    unknown[label+"_included"]="INCOMPLETE_COUNT"
                    return len(linked),"RELATIONSHIP_IDENTIFIER_COUNT",None
                prices=included
                points={}
                observation="RELATIONSHIP_INCLUDED_RESOURCES"
            else:
                return None,"UNKNOWN",None
            counts=collections.Counter()
            lookups=0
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
                    point_id=identity(point,"appPricePoints")
                    # Fallback point details are bound to observed price rows.
                    # Bound to 8 distinct manual points to avoid unbounded
                    # requests/rate limits. Automatic rows lacking values
                    # remain unknown, never assumed derived or free.
                    if point_id not in points and kind=="manual" and lookups<8:
                        lookups+=1
                        detail=one(label+"_point_"+str(lookups),f"/v3/appPricePoints/{point_id}",{"fields[appPricePoints]":"customerPrice"},"appPricePoints")
                        if detail is not None:
                            require(identity(detail,"appPricePoints")==point_id)
                        points[point_id]=attrs(detail).get("customerPrice") if detail else None
                    customer=Decimal(points[point_id])
                    require(customer.is_finite() and customer>=0)
                    counts["free" if customer==0 else "paid"]+=1
                except (KeyError,TypeError,ValueError,InvalidOperation):
                    counts["unknown"]+=1
            return len(prices),observation,dict(sorted(counts.items()))
        for kind in ("manual","automatic"):
            count,observation,statuses=read_prices(kind)
            report["provider"][kind+"_price_rows"]=count
            report["provider"][kind+"_price_observation"]=observation
            report["provider"][kind+"_price_status_counts"]=statuses
    availability, availability_observation = related_single("availability",f"/v1/apps/{APP}","appAvailabilityV2","appAvailabilities",{"fields[appAvailabilities]":"availableInNewTerritories"},"/v2/appAvailabilities/{id}")
    report["provider"]["availability_observation"]=availability_observation
    report["provider"]["availability_present"] = True if availability else (False if availability_observation=="RELATIONSHIP_EXPLICIT_NULL" else None)
    if availability:
        aid = identity(availability,"appAvailabilities")
        territory = many("territories",f"/v2/appAvailabilities/{aid}/territoryAvailabilities",{"fields[territoryAvailabilities]":"available,contentStatuses"},"territoryAvailabilities")
        if territory is not None:
            statuses = collections.Counter()
            for row in territory:
                for status in attrs(row).get("contentStatuses",[]) or []:
                    statuses[status if isinstance(status,str) and re.fullmatch(r"[A-Z_]{2,100}",status) else "UNKNOWN"] += 1
            report["provider"]["territory_counts"] = {"total":len(territory),"available":sum(attrs(r).get("available") is True for r in territory),"content_status_counts":dict(sorted(statuses.items()))}

    declarations = many("encryption_declarations",f"/v1/apps/{APP}/appEncryptionDeclarations",{"fields[appEncryptionDeclarations]":ENCRYPTION_FIELDS},"appEncryptionDeclarations")
    observation="DIRECT_RESOURCE_COLLECTION" if declarations is not None else "UNKNOWN"
    if declarations is None and unknown.get("encryption_declarations")=="HTTP_404":
        alternate=many("encryption_declarations_filtered","/v1/appEncryptionDeclarations",{"filter[app]":APP,"fields[appEncryptionDeclarations]":ENCRYPTION_FIELDS+",app"},"appEncryptionDeclarations")
        if alternate is not None:
            verified=True
            for d in alternate:
                rel=d.get("relationships",{}).get("app",{}).get("data")
                if rel is not None:
                    require(identity(rel,"apps")==APP)
                else:
                    did=identity(d,"appEncryptionDeclarations")
                    parent=one("encryption_filtered_parent",f"/v1/appEncryptionDeclarations/{did}/app",{"fields[apps]":"bundleId"},"apps")
                    if parent is None:
                        verified=False
                        break
                    require(identity(parent,"apps")==APP and attrs(parent).get("bundleId")==listing.BUNDLE)
            if verified:
                declarations=alternate
                observation="EXACT_APP_FILTERED_COLLECTION"
            else:
                unknown["encryption_declarations_filtered"]="RELATIONSHIP_NOT_VERIFIED"
    report["provider"]["encryption_declarations_observation"]=observation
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
            enc,enc_observation=related_single(platform+"_candidate_encryption",f"/v1/builds/{bid}","appEncryptionDeclaration","appEncryptionDeclarations",{"fields[appEncryptionDeclarations]":"platform,appEncryptionDeclarationState"},"/v1/appEncryptionDeclarations/{id}")
            if enc is not None:
                observed_platform=attrs(enc).get("platform")
                require(observed_platform is None or observed_platform==platform)
            out["known_candidate"] = {"build":bn,"audience":enum(ba.get("buildAudienceType"),{"APP_STORE_ELIGIBLE","INTERNAL_ONLY"}),"processing":enum(ba.get("processingState"),{"VALID","PROCESSING","FAILED","INVALID"}),"expired":ba.get("expired") if type(ba.get("expired")) is bool else "UNKNOWN","uses_non_exempt_encryption":ba.get("usesNonExemptEncryption") if type(ba.get("usesNonExemptEncryption")) is bool else "UNKNOWN","linked_declaration":enum(attrs(enc).get("appEncryptionDeclarationState"),ENCRYPTION_STATES) if enc else ("UNLINKED_CONFIRMED" if enc_observation=="RELATIONSHIP_EXPLICIT_NULL" else "NOT_VERIFIED"),"linked_declaration_observation":enc_observation}
    report["non_regulatory_draft_proposal"] = propose_initial_draft(report, load_draft_proposal())
    return report

def load_draft_proposal(root=P.parents[1]):
    proposal=json.loads((root/"docs/store-listings/apple-initial-draft-followup-plan.json").read_text(encoding="utf-8"))
    require(proposal["schema"]==1 and proposal["purpose"]=="source-only draft copy candidates; no Apple mutations authorized" and proposal["known_marketing_version"]==MARKETING)
    require(proposal["copyright_source"]=="LICENSE" and ("Copyright "+proposal["copyright_candidate"]) in (root/"LICENSE").read_text(encoding="utf-8"))
    require(proposal["review_notes_sources"]==["README.md","assets/legal/apple-privacy.md","assets/legal/apple-support.md","docs/store-listings/apple-initial-draft.json"])
    require(all((root/rel).is_file() for rel in proposal["review_notes_sources"]))
    require(present(proposal["review_notes_candidate"]) and len(proposal["review_notes_candidate"])<=4000)
    return proposal

def propose_initial_draft(report, proposal):
    """Pure proposal. No credential access, mutation, or permission claim.

    Existing nonempty owner text is preserved; unknown/missing data never
    authorizes a PATCH. Even the known eligible number still needs the
    independent exact signed/public product and native review receipt.
    """
    result={"mutations_authorized":False,"platforms":{}}
    for platform in VERSIONS:
        state=report["platforms"][platform]
        editable=state.get("state")=="PREPARE_FOR_SUBMISSION"
        candidate=state.get("known_candidate") or {}
        candidate_matches=(
            candidate.get("build")==CANDIDATES[platform] and
            candidate.get("audience")=="APP_STORE_ELIGIBLE" and
            candidate.get("processing")=="VALID" and candidate.get("expired") is False and
            candidate["build"] in (state.get("eligible_builds") or []))
        actual_version=state.get("draft_version","UNKNOWN")
        version_state=("ALREADY_MATCHES" if actual_version==MARKETING else
                       "HOLD_NO_EDITABLE_DRAFT" if not editable else
                       "HOLD_UNKNOWN_VERSION" if actual_version=="UNKNOWN" else
                       "HOLD_NO_VERIFIED_PUBLIC_BUILD" if not candidate_matches else
                       "HOLD_EXACT_SIGNED_PRODUCT_AND_BUILD_SELECTION_RECEIPT")
        copyright_state=("PRESERVE_EXISTING" if state.get("copyright_present") is True else
                         "PROPOSE_AWAIT_OWNER_RIGHTS" if editable and state.get("copyright_present") is False else "HOLD_UNKNOWN_OR_NOT_EDITABLE")
        notes_state=("PRESERVE_EXISTING" if state.get("review_notes_present") is True else
                     "PROPOSE_AWAIT_NATIVE_CANDIDATE_EVIDENCE" if editable and state.get("review_notes_present") is False else "HOLD_UNKNOWN_OR_NOT_EDITABLE")
        result["platforms"][platform]={
            "versionString":{"current":actual_version,"proposed":MARKETING,"status":version_state,
                             "preconditions":proposal["version_required_before_write"]},
            "copyright":{"proposed":proposal["copyright_candidate"],"status":copyright_state,
                         "preconditions":proposal["copyright_required_before_write"]},
            "review_notes":{"proposed":proposal["review_notes_candidate"],"status":notes_state,
                            "preconditions":proposal["review_notes_required_before_write"]}}
    return result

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
