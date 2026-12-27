import importlib.util
import json
from pathlib import Path
import unittest
from unittest.mock import patch
from urllib.error import HTTPError

P=Path(__file__).resolve().parents[1]/"public-store-readiness-audit.py"
spec=importlib.util.spec_from_file_location("audit",P)
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
L=m.listing
def resource(typ,i,**a): return {"type":typ,"id":i,"attributes":a}
def doc(data): return {"data":data}
def uuid(n): return f"00000000-0000-4000-8000-{n:012d}"

class Fake:
    def __init__(self):
        self.calls=[]
        self.results={
            f"/v1/apps/{m.APP}":doc(resource("apps",m.APP,bundleId=L.BUNDLE,primaryLocale="en-US",contentRightsDeclaration="USES_THIRD_PARTY_CONTENT")),
            f"/v1/apps/{m.APP}/appInfos":doc([resource("appInfos",m.INFO,state="PREPARE_FOR_SUBMISSION",appStoreAgeRating="UNRATED")]),
            f"/v1/apps/{m.APP}/appStoreVersions":doc([resource("appStoreVersions",vid,platform=platform,versionString="1.0",appVersionState="PREPARE_FOR_SUBMISSION",reviewType="APP_STORE",releaseType="MANUAL") for platform,vid in m.VERSIONS.items()]),
            f"/v1/appInfos/{m.INFO}/primaryCategory":doc(resource("appCategories","HEALTH_AND_FITNESS")),
            f"/v1/appInfos/{m.INFO}/secondaryCategory":doc(None),
            f"/v1/appInfos/{m.INFO}/relationships/secondaryCategory":doc(None),
            f"/v1/appInfos/{m.INFO}/ageRatingDeclaration":doc(resource("ageRatingDeclarations",uuid(1),healthOrWellnessTopics=True,advertising=False,medicalOrTreatmentInformation="NONE",ageRatingOverrideV2="NONE")),
            f"/v1/apps/{m.APP}/appPriceSchedule":doc(resource("appPriceSchedules",uuid(2))),
            f"/v1/appPriceSchedules/{uuid(2)}/manualPrices":{"data":[{**resource("appPrices",uuid(3),manual=True),"relationships":{"appPricePoint":{"data":{"id":"price1","type":"appPricePoints"}}}}],"included":[resource("appPricePoints","price1",customerPrice="0.00")]},
            f"/v1/appPriceSchedules/{uuid(2)}/automaticPrices":doc([]),
            f"/v1/apps/{m.APP}/appAvailabilityV2":doc(resource("appAvailabilities",uuid(4))),
            f"/v2/appAvailabilities/{uuid(4)}/territoryAvailabilities":doc([resource("territoryAvailabilities","USA",available=True,contentStatuses=["AVAILABLE_FOR_SALE_UNRELEASED_APP"]),resource("territoryAvailabilities","FRA",available=False,contentStatuses=["MISSING_RATING"])]),
            f"/v1/apps/{m.APP}/appEncryptionDeclarations":doc([resource("appEncryptionDeclarations",uuid(5),platform="IOS",appEncryptionDeclarationState="IN_REVIEW")]),
            f"/v1/apps/{m.APP}/reviewSubmissions":doc([])
        }
        manifest=L.load_manifest()
        j=20
        for parent,kind,path in L.listing_groups():
            allrows=[]
            for lang in sorted(L.LOCALES):
                i=L.EN_IDS[parent] if lang=="en-US" else uuid(j);j+=1
                allrows.append(resource(kind,i,locale=lang,**L.desired(manifest,lang,kind)))
                if kind=="appStoreVersionLocalizations":
                    self.results[f"/v1/appStoreVersionLocalizations/{i}/placements"]=doc([])
            self.results[path]=doc(allrows)
        for platform,vid in m.VERSIONS.items():
            self.results[f"/v1/appStoreVersions/{vid}/appStoreReviewDetail"]=doc(resource("appStoreReviewDetails",uuid(j),contactFirstName="EXAMPLE_SENSITIVE_NAME",contactLastName="EXAMPLE_SENSITIVE_NAME",contactEmail="EXAMPLE_SENSITIVE_EMAIL",contactPhone="EXAMPLE_SENSITIVE_PHONE",notes="EXAMPLE_SENSITIVE_NOTE",demoAccountPassword="SECRET_SHOULD_NOT_APPEAR",demoAccountRequired=False));j+=1
            self.results[f"/v1/appStoreVersions/{vid}/build"]=doc(None)
        self.build=resource("builds",uuid(100),version="294",processingState="VALID",buildAudienceType="INTERNAL_ONLY",expired=False,usesNonExemptEncryption=True)
        self.results[f"/v1/builds/{uuid(100)}/appEncryptionDeclaration"]=doc(resource("appEncryptionDeclarations",uuid(5),appEncryptionDeclarationState="IN_REVIEW",codeValue="SECRET_SHOULD_NOT_APPEAR"))
    def get(self,path,params):
        self.calls.append((path,params))
        if path=="/v1/builds":
            assert params["filter[app]"]==m.APP and params["filter[preReleaseVersion.version]"]==m.MARKETING
            return doc([self.build] if params["filter[preReleaseVersion.platform]"]=="IOS" else [])
        val=self.results[path]
        if isinstance(val,Exception):raise val
        return val

class Readiness(unittest.TestCase):
    def test_readiness_exact_five_locales_and_distinct_build_audiences(self):
        f=Fake()
        out=m.audit(f,L.load_manifest())
        self.assertEqual(out["provider"]["exact_shared_localizations"],5)
        for platform in m.VERSIONS:
            self.assertFalse(out["platforms"][platform]["matches_known_marketing_version"])
            self.assertEqual(out["platforms"][platform]["exact_localizations"],5)
            self.assertTrue(out["platforms"][platform]["review_contact_complete"])
        self.assertEqual(out["provider"]["manual_price_status_counts"],{"free":1})
        self.assertEqual(out["provider"]["territory_counts"]["available"],1)
        self.assertEqual(out["platforms"]["IOS"]["known_candidate"]["audience"],"INTERNAL_ONLY")
        self.assertEqual(out["platforms"]["IOS"]["known_candidate"]["linked_declaration"],"IN_REVIEW")
        self.assertEqual(out["platforms"]["IOS"]["eligible_builds"],[])
        self.assertIsNone(out["platforms"]["MAC_OS"]["known_candidate"])
        self.assertNotIn("EXAMPLE_SENSITIVE",json.dumps(out));self.assertNotIn("SECRET_SHOULD_NOT_APPEAR",json.dumps(out))
        self.assertGreater(len(out["external_gates"]),0)

    def test_non_regulatory_proposal_is_held_and_preserves_existing_notes(self):
        f=Fake()
        out=m.audit(f,L.load_manifest())
        plan=out["non_regulatory_draft_proposal"]
        self.assertFalse(plan["mutations_authorized"])
        for platform in m.VERSIONS:
            row=plan["platforms"][platform]
            self.assertEqual(row["versionString"]["status"],"HOLD_NO_VERIFIED_PUBLIC_BUILD")
            self.assertEqual(row["copyright"]["status"],"PROPOSE_AWAIT_OWNER_RIGHTS")
            self.assertEqual(row["review_notes"]["status"],"PRESERVE_EXISTING")
        self.assertNotIn("EXAMPLE_SENSITIVE",json.dumps(plan))
        altered=out["platforms"]["IOS"]
        altered["review_notes_present"]=False
        altered["known_candidate"]={"build":"294","audience":"APP_STORE_ELIGIBLE","processing":"VALID","expired":False}
        altered["eligible_builds"]=["294"]
        nextplan=m.propose_initial_draft(out,m.load_draft_proposal())["platforms"]["IOS"]
        self.assertEqual(nextplan["versionString"]["status"],"HOLD_EXACT_SIGNED_PRODUCT_AND_BUILD_SELECTION_RECEIPT")
        self.assertEqual(nextplan["review_notes"]["status"],"PROPOSE_AWAIT_NATIVE_CANDIDATE_EVIDENCE")
        altered["state"]="WAITING_FOR_REVIEW"
        held=m.propose_initial_draft(out,m.load_draft_proposal())["platforms"]["IOS"]
        self.assertEqual(held["review_notes"]["status"],"HOLD_UNKNOWN_OR_NOT_EDITABLE")

    def test_identity_boundary_no_further_queries(self):
        f=Fake();f.results[f"/v1/apps/{m.APP}"]["data"]["attributes"]["bundleId"]="wrong"
        with self.assertRaises(ValueError):m.audit(f,L.load_manifest())
        self.assertEqual(len(f.calls),1)

    def test_wrong_platform_or_info_rejected(self):
        f=Fake();f.results[f"/v1/apps/{m.APP}/appStoreVersions"]["data"][0]["attributes"]["platform"]="MAC_OS"
        with self.assertRaises(ValueError):m.audit(f,L.load_manifest())
        self.assertEqual(len(f.calls),3)

    def test_forbidden_unknown_does_not_become_empty(self):
        f=Fake();f.results[f"/v1/apps/{m.APP}/appEncryptionDeclarations"]=m.Unavailable("HTTP_403")
        f.results[f"/v1/apps/{m.APP}/appPriceSchedule"]=m.Unavailable("HTTP_404")
        f.results[f"/v1/apps/{m.APP}/relationships/appPriceSchedule"]=m.Unavailable("HTTP_404")
        out=m.audit(f,L.load_manifest())
        self.assertIsNone(out["provider"]["encryption_declarations"])
        self.assertEqual(out["unknown"]["encryption_declarations"],"HTTP_403")
        self.assertIsNone(out["provider"]["price_schedule_present"])
        self.assertIn("price_schedule",out["unknown"])

    def test_age_answers_validate_types_and_exclude_overrides(self):
        f=Fake();a=f.results[f"/v1/appInfos/{m.INFO}/ageRatingDeclaration"]["data"]["attributes"]
        a["gambling"]="NONE"  # boolean field, invalid string
        a["violenceRealistic"]=False  # frequency field, invalid boolean
        out=m.audit(f,L.load_manifest())["provider"]
        self.assertEqual(out["age_declaration_answer_count"],3)
        self.assertEqual(out["age_question_field_count"],26)
        self.assertIn("gambling",out["age_questions_unanswered_or_invalid"])
        self.assertIn("violenceRealistic",out["age_questions_unanswered_or_invalid"])
        self.assertNotIn("advertising",out["age_questions_unanswered_or_invalid"])
        self.assertEqual(out["age_override_fields_present"],["ageRatingOverrideV2"])

    def test_authoritative_documented_availability_and_category_relationship(self):
        f=Fake()
        f.results[f"/v1/apps/{m.APP}/appAvailabilityV2"]=m.Unavailable("HTTP_404")
        f.results[f"/v1/apps/{m.APP}/relationships/appAvailabilityV2"]=doc(resource("appAvailabilities",uuid(4)))
        f.results[f"/v2/appAvailabilities/{uuid(4)}"]=doc(resource("appAvailabilities",uuid(4)))
        f.results[f"/v1/appInfos/{m.INFO}/primaryCategory"]=m.Unavailable("HTTP_404")
        f.results[f"/v1/appInfos/{m.INFO}/relationships/primaryCategory"]=doc(resource("appCategories","HEALTH_AND_FITNESS"))
        out=m.audit(f,L.load_manifest())
        self.assertEqual(out["unknown"]["availability"],"HTTP_404")
        self.assertEqual(out["provider"]["availability_observation"],"RELATIONSHIP_RESOURCE")
        self.assertEqual(out["provider"]["territory_counts"]["available"],1)
        self.assertEqual(out["provider"]["primaryCategory"],"HEALTH_AND_FITNESS")
        self.assertEqual(out["provider"]["secondaryCategory"],"UNASSIGNED_CONFIRMED")
        self.assertTrue(all(m.allowed_read(p,q) for p,q in f.calls))

    def test_denied_routes_stay_unknown_and_are_not_retried(self):
        f=Fake();f.results[f"/v1/apps/{m.APP}/appAvailabilityV2"]=m.Unavailable("HTTP_403")
        f.results[f"/v1/appPriceSchedules/{uuid(2)}/manualPrices"]=m.Unavailable("HTTP_403")
        out=m.audit(f,L.load_manifest())
        self.assertIsNone(out["provider"]["availability_present"])
        self.assertIsNone(out["provider"]["manual_price_rows"])
        self.assertNotIn(f"/v1/apps/{m.APP}/relationships/appAvailabilityV2",[p for p,_ in f.calls])
        self.assertNotIn(f"/v1/appPriceSchedules/{uuid(2)}/relationships/manualPrices",[p for p,_ in f.calls])

    def test_independent_explicit_null_is_not_inferred_from_404(self):
        f=Fake();f.results[f"/v1/apps/{m.APP}/appAvailabilityV2"]=m.Unavailable("HTTP_404")
        f.results[f"/v1/apps/{m.APP}/relationships/appAvailabilityV2"]=doc(None)
        out=m.audit(f,L.load_manifest())
        self.assertEqual(out["unknown"]["availability"],"HTTP_404")
        self.assertFalse(out["provider"]["availability_present"])
        self.assertEqual(out["provider"]["availability_observation"],"RELATIONSHIP_EXPLICIT_NULL")
        self.assertNotIn("territory_counts",out["provider"])

    def test_manual_price_relationship_count_and_exact_parent_include(self):
        f=Fake();p=f"/v1/appPriceSchedules/{uuid(2)}"
        real=f.results[p+"/manualPrices"]
        f.results[p+"/manualPrices"]=m.Unavailable("HTTP_404")
        f.results[p+"/relationships/manualPrices"]=doc([resource("appPrices",uuid(3))])
        f.results[p]={"data":resource("appPriceSchedules",uuid(2)),"included":real["data"]}
        f.results["/v3/appPricePoints/price1"]=doc(resource("appPricePoints","price1",customerPrice="0.00"))
        out=m.audit(f,L.load_manifest())
        self.assertEqual(out["unknown"]["manual_prices"],"HTTP_404")
        self.assertEqual(out["provider"]["manual_price_rows"],1)
        self.assertEqual(out["provider"]["manual_price_observation"],"RELATIONSHIP_INCLUDED_RESOURCES")
        self.assertEqual(out["provider"]["manual_price_status_counts"],{"free":1})
        self.assertTrue(all(m.allowed_read(p,q) for p,q in f.calls))
        f.results[p]={"data":resource("appPriceSchedules",uuid(2)),"included":[]}
        out=m.audit(f,L.load_manifest())
        self.assertEqual(out["provider"]["manual_price_rows"],1)
        self.assertIsNone(out["provider"]["manual_price_status_counts"])
        self.assertEqual(out["unknown"]["manual_prices_included"],"INCOMPLETE_COUNT")

    def test_filtered_encryption_and_explicit_build_unlinked(self):
        f=Fake();f.results[f"/v1/apps/{m.APP}/appEncryptionDeclarations"]=m.Unavailable("HTTP_404")
        f.results["/v1/appEncryptionDeclarations"]=doc([{**resource("appEncryptionDeclarations",uuid(5),platform="IOS",appEncryptionDeclarationState="IN_REVIEW"),"relationships":{"app":{"data":resource("apps",m.APP)}}}])
        build=f"/v1/builds/{uuid(100)}"
        f.results[build+"/appEncryptionDeclaration"]=doc(None)
        f.results[build+"/relationships/appEncryptionDeclaration"]=doc(None)
        out=m.audit(f,L.load_manifest())
        self.assertEqual(out["unknown"]["encryption_declarations"],"HTTP_404")
        self.assertEqual(out["provider"]["encryption_declarations_observation"],"EXACT_APP_FILTERED_COLLECTION")
        self.assertEqual(out["provider"]["encryption_declarations"],[{"platform":"IOS","state":"IN_REVIEW"}])
        self.assertEqual(out["platforms"]["IOS"]["known_candidate"]["linked_declaration"],"UNLINKED_CONFIRMED")
        self.assertTrue(all(m.allowed_read(p,q) for p,q in f.calls))
        f.results["/v1/appEncryptionDeclarations"]["data"][0]["relationships"]["app"]["data"]["id"]="other"
        with self.assertRaises(ValueError):m.audit(f,L.load_manifest())

    def test_bad_id_blocks_dynamic_relationship(self):
        f=Fake();f.results[f"/v1/apps/{m.APP}/appAvailabilityV2"]["data"]["id"]="../apps/other"
        with self.assertRaises(ValueError):m.audit(f,L.load_manifest())
        self.assertFalse(any("../" in p for p,_ in f.calls))

    def test_read_allowlist_rejects_other_apps_routes_and_build_scope(self):
        for path,params in (("/v1/apps/123",{}),("/v1/apps/6852250373/betaTesters",{}),("/v1/builds",{"filter[app]":"wrong"}),("/v1/builds/1/diagnosticSignatures",{}),("/v1/appPriceSchedules/%2e%2e/manualPrices",{})):
            with self.subTest(path=path),self.assertRaises(ValueError):m.allowed_read(path,params)
        f=Fake();m.audit(f,L.load_manifest())
        self.assertTrue(all(m.allowed_read(p,q) for p,q in f.calls))

    def test_context_only_exact_protected_main_dispatch(self):
        env={"GITHUB_REPOSITORY":"ocfproject-org/ocf-app","GITHUB_REF":"refs/heads/main","GITHUB_REF_PROTECTED":"true","GITHUB_EVENT_NAME":"workflow_dispatch","GITHUB_RUN_ATTEMPT":"1","GITHUB_WORKFLOW_REF":"ocfproject-org/ocf-app/.github/workflows/apple-public-store-readiness.yml@refs/heads/main","GITHUB_SHA":"a"*40,"OCF_REVIEWED_READINESS_SHA":"a"*40}
        m.validate_context(env)
        for k in env:
            with self.subTest(k=k),self.assertRaises(ValueError):m.validate_context({**env,k:"wrong"})

    def test_request_get_no_body_no_external_redirect_and_http_redaction(self):
        c=m.Client(None,"fixture","fixture")
        class Response:
            def __enter__(self):return self
            def __exit__(self,*args): pass
            def read(self,*args):return b'{"data":[],"links":{"next":"https://unsafe.example/"}}'
        with patch.object(m.listing,"token",return_value="synthetic"),patch.object(c.opener,"open",return_value=Response()) as call:
            with self.assertRaisesRegex(m.Unavailable,"PAGINATED"):c.get(f"/v1/apps/{m.APP}",{"limit":"200"})
            req=call.call_args.args[0];self.assertEqual(req.get_method(),"GET");self.assertIsNone(req.data)
            self.assertEqual(req.full_url,f"https://api.appstoreconnect.apple.com/v1/apps/{m.APP}?limit=200")
            with self.assertRaises(ValueError):c.get("https://unsafe.example",{})
        with patch.object(m.listing,"token",return_value="synthetic"),patch.object(c.opener,"open",side_effect=HTTPError("https://unsafe.example",403,"secret message",{},None)):
            with self.assertRaisesRegex(m.Unavailable,"HTTP_403"):c.get(f"/v1/apps/{m.APP}",{})
        with self.assertRaises(Exception):m.listing.asc.NoRedirect().redirect_request(None,None,302,"","", "https://unsafe.example")

if __name__=="__main__":unittest.main()
