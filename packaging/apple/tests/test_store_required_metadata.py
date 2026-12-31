import importlib.util
import pathlib
import unittest
from copy import deepcopy
from uuid import UUID

P=pathlib.Path(__file__).resolve().parents[1]/"store-required-metadata.py"
spec=importlib.util.spec_from_file_location("metadata",P)
m=importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

def row(kind,id,attrs):
    return {"type":kind,"id":id,"attributes":attrs}

class Fixture:
    def __init__(self):
        self.approved={}
        self.writes=[]
        self.seq=0
        self.data={
            m.APP_PATH:row("apps",m.APP,{"bundleId":m.BUNDLE,"contentRightsDeclaration":None,"isOrEverWasMadeForKids":False}),
            m.APP_PATH+"/appInfos":[row("appInfos",m.INFO,{"state":"PREPARE_FOR_SUBMISSION"})],
            m.APP_PATH+"/appStoreVersions":[row("appStoreVersions",vid,{"platform":platform,"versionString":"1.0","appVersionState":"PREPARE_FOR_SUBMISSION"}) for platform,vid in m.VERSIONS.items()],
            m.INFO_PATH+"/relationships/primaryCategory":None,
            m.CAT_PATH:row("appCategories",m.CATEGORY["id"],{"platforms":list(m.VERSIONS)}),
            m.AGE_PATH:row("ageRatingDeclarations",m.AGE_ID,{**dict.fromkeys(m.RATINGS), "ageRatingOverrideV2":"NONE","kidsAgeBand":None}),
        }
        for version in self.data[m.APP_PATH+"/appStoreVersions"]:
            vid=version["id"]
            version["attributes"].update(copyright=None,releaseType="MANUAL")
            path=f"{m.V}/appStoreVersions/{vid}"
            self.data[path]=version
            self.data[path+"/relationships/build"]=None
        initial=m.existing.load_manifest()
        for parent,kind,path in m.existing.listing_groups():
            self.data[path]=[row(kind,m.existing.EN_IDS[parent] if lang=="en-US" else self.uuid(),{"locale":lang,**m.existing.desired(initial,lang,kind),**({"privacyPolicyText":None} if parent==m.INFO else {})}) for lang in sorted(m.LOC)]
        self.data[f"{m.V}/appStoreVersions/{m.VERSIONS['TV_OS']}/appStoreVersionLocalizations"]=[row("appStoreVersionLocalizations",self.uuid(),{"locale":lang,**m.existing.desired(initial,lang,"appStoreVersionLocalizations"),"description":None}) for lang in sorted(m.LOC)]
        for path,rid in m.REVIEW_PATHS.items():
            self.data[path]=row("appStoreReviewDetails",rid,dict.fromkeys(m.CONTACT_KEYS))
    def uuid(self):
        self.seq+=1
        return str(UUID(int=self.seq))
    def request(self,method,path,payload=None):
        m.allowed(method,path,payload,self.approved)
        if method=="GET":
            return deepcopy(self.data[path])
        self.writes.append(path)
        d=payload["data"]
        if "relationships" in d:
            self.data[m.INFO_PATH+"/relationships/primaryCategory"]={"type":"appCategories","id":m.CATEGORY["id"]}
        else:
            for values in self.data.values():
                for r in values if isinstance(values,list) else [values]:
                    if r is not None and r.get("id")==d["id"] and r.get("type")==d["type"]:
                        r["attributes"].update(d["attributes"])
        return d

class TestRequiredMetadata(unittest.TestCase):
    def setUp(self):
        self.f=Fixture()
        self.doc=m.manifest()
        self.contact={"contactFirstName":"Example","contactLastName":"Reviewer","contactEmail":"reviewer@example.invalid","contactPhone":"+15550101010"}
    def run_scope(self,scope,kwargs=None):
        kw=kwargs or {}
        n=m.sync(self.f,scope,self.doc,**kw)
        self.assertGreater(n,0)
        self.assertFalse(self.f.writes)
        self.assertEqual(n,m.sync(self.f,scope,self.doc,True,**kw))
        self.assertEqual(0,m.sync(self.f,scope,self.doc,True,**kw))
    def test_category(self):
        self.run_scope("category")
    def test_ratings(self):
        self.run_scope("ratings")
        self.assertEqual("NONE",self.f.data[m.AGE_PATH]["attributes"]["contests"])
        self.assertEqual("NONE",self.f.data[m.AGE_PATH]["attributes"]["gamblingSimulated"])
    def test_ratings_readback_aliases_are_idempotent(self):
        self.f.data[m.AGE_PATH]["attributes"].update(m.RATINGS)
        for field,(legacy,current) in m.RATING_READBACK_ALIASES.items():
            self.f.data[m.AGE_PATH]["attributes"][field]=legacy
        self.assertEqual(0,m.sync(self.f,"ratings",self.doc,True))
        self.assertFalse(self.f.writes)

    def test_ratings_delayed_whole_patch_canonicalizes_aliases(self):
        original=self.f.request
        old=deepcopy(self.f.data[m.AGE_PATH])
        stale=True
        delays=[]
        def apply(method,path,payload=None):
            nonlocal stale
            result=original(method,path,payload)
            if method=="PATCH":
                self.assertEqual(payload["data"]["attributes"],m.RATINGS)
                for field,(legacy,current) in m.RATING_READBACK_ALIASES.items():
                    self.f.data[m.AGE_PATH]["attributes"][field]=legacy
            if method=="GET" and path==m.AGE_PATH and self.f.writes and stale:
                stale=False
                return deepcopy(old)
            return result
        self.f.request=apply
        self.assertEqual(1,m.sync(self.f,"ratings",self.doc,True,sleeper=delays.append))
        self.assertEqual([2],delays)
        self.assertEqual([f"{m.V}/ageRatingDeclarations/{m.AGE_ID}"],self.f.writes)
        self.assertEqual(0,m.sync(self.f,"ratings",self.doc,True))

    def test_ratings_incorrect_semantic_aliases_fail_closed(self):
        a=self.f.data[m.AGE_PATH]["attributes"]
        for field,bad in [("medicalOrTreatmentInformation","INFREQUENT_OR_MILD"),
                          ("sexualContentOrNudity","FREQUENT_OR_INTENSE"),
                          ("contests","INFREQUENT_OR_MILD"),
                          ("gambling","INFREQUENT_OR_MILD"),
                          ("ageRatingOverrideV2","FREQUENT_OR_INTENSE")]:
            with self.subTest(field=field):
                a.update(m.RATINGS)
                a["ageRatingOverrideV2"]="NONE"
                a[field]=bad
                with self.assertRaises(ValueError):
                    m.sync(self.f,"ratings",self.doc,True)
                self.assertFalse(self.f.writes)

    def test_wrong_age_declaration_identity_never_patched(self):
        self.f.data[m.AGE_PATH]["id"]=self.f.uuid()
        with self.assertRaisesRegex(ValueError,"Unexpected resource identity"):
            m.sync(self.f,"ratings",self.doc,True)
        self.assertFalse(self.f.writes)
        rid=self.f.data[m.AGE_PATH]["id"]
        path=f"{m.V}/ageRatingDeclarations/{rid}"
        payload={"data":{"type":"ageRatingDeclarations","id":rid,"attributes":m.RATINGS}}
        with self.assertRaisesRegex(ValueError,"Unapproved age declaration identity"):
            m.allowed("PATCH",path,payload,{path:payload})

    def test_tv(self):
        baseline={path:deepcopy(self.f.data[path]) for parent,kind,path in m.existing.listing_groups() if parent!=m.INFO}
        self.run_scope("tv-draft")
        self.assertEqual(10,len(self.f.writes))
        self.assertEqual(baseline,{k:self.f.data[k] for k in baseline})
    def test_contact(self):
        self.run_scope("review-contact",{"contact":self.contact,"owner":True})
        self.assertEqual(3,len(self.f.writes))
    def test_rights(self):
        self.run_scope("rights",{"owner":True})
    def test_copyright_sets_only_exact_three_versions_and_is_idempotent(self):
        path=f"{m.V}/appStoreVersions/{m.VERSIONS['IOS']}"
        self.f.data[path+"/relationships/build"]={"type":"builds","id":self.f.uuid()}
        before=deepcopy(self.f.data)
        self.run_scope("copyright",{"owner":True})
        self.assertEqual(set(self.f.writes),m.VERSION_PATHS)
        self.assertEqual(len(self.f.writes),3)
        for old in before[m.APP_PATH+"/appStoreVersions"]:
            old["attributes"].update(m.COPYRIGHT)
        self.assertEqual(before,self.f.data)

    def test_copyright_approval_conflict_identity_and_build_link_fail_closed(self):
        for case in ("no-owner","existing-other","wrong-platform","changed-state","malformed-build","changed-release-type"):
            with self.subTest(case=case):
                self.f=Fixture()
                path=f"{m.V}/appStoreVersions/{m.VERSIONS['IOS']}"
                a=self.f.data[path]["attributes"]
                if case=="existing-other":a["copyright"]="Existing owner"
                if case=="wrong-platform":self.f.data[path]=row("appStoreVersions",m.VERSIONS['IOS'],{**a,"platform":"MAC_OS"})
                if case=="changed-state":a["appVersionState"]="READY_FOR_REVIEW"
                if case=="malformed-build":self.f.data[path+"/relationships/build"]={"type":"builds","id":"bad"}
                if case=="changed-release-type":del a["releaseType"]
                with self.assertRaises(ValueError):m.sync(self.f,"copyright",self.doc,True,owner=case!="no-owner")
                self.assertFalse(self.f.writes)

    def test_copyright_unexpected_readback_build_change_stops_without_retry(self):
        original=self.f.request
        def changed(method,path,payload=None):
            result=original(method,path,payload)
            if method=="PATCH":self.f.data[path+"/relationships/build"]={"type":"builds","id":self.f.uuid()}
            return result
        self.f.request=changed
        with self.assertRaisesRegex(ValueError,"Unexpected readback change"):
            m.sync(self.f,"copyright",self.doc,True,owner=True)
        self.assertEqual(len(self.f.writes),1)

    def test_copyright_allowlist_rejects_wrong_value_fields_and_version(self):
        for rid,attrs in ((self.f.uuid(),m.COPYRIGHT),(m.VERSIONS['IOS'],{"copyright":"somebody else"}),
                          (m.VERSIONS['IOS'],{"releaseType":"AFTER_APPROVAL"})):
            path=f"{m.V}/appStoreVersions/{rid}"
            payload={"data":{"type":"appStoreVersions","id":rid,"attributes":attrs}}
            with self.assertRaises(ValueError):m.allowed("PATCH",path,payload,{path:payload})

    def test_rights_and_phone_require_owner(self):
        for scope,kw in [("rights",{}),("review-contact",{"contact":self.contact})]:
            with self.assertRaises(ValueError):m.sync(self.f,scope,self.doc,True,**kw)
        self.assertFalse(self.f.writes)
    def test_bad_phone(self):
        self.contact["contactPhone"]="not a phone"
        with self.assertRaises(ValueError):m.sync(self.f,"review-contact",self.doc,True,self.contact,True)
    def test_wrong_record(self):
        self.f.data[m.APP_PATH]["attributes"]["bundleId"]="unrelated"
        with self.assertRaises(ValueError):m.sync(self.f,"category",self.doc,True)
    def test_noneditable(self):
        self.f.data[m.APP_PATH+"/appStoreVersions"][2]["attributes"]["appVersionState"]="READY_FOR_REVIEW"
        with self.assertRaises(ValueError):m.sync(self.f,"ratings",self.doc,True)
    def test_changed_shared_or_inherited(self):
        p=f"{m.V}/appStoreVersions/{m.VERSIONS['TV_OS']}/appStoreVersionLocalizations"
        self.f.data[p][2]["attributes"]["promotionalText"]="owner-edited"
        with self.assertRaises(ValueError):m.sync(self.f,"tv-draft",self.doc,True)
        self.assertFalse(self.f.writes)
    def test_uncertain_write_never_retried(self):
        original=self.f.request
        def ambiguous(method,path,payload=None):
            resp=original(method,path,payload)
            if method=="PATCH":raise OSError("uncertain")
            return resp
        self.f.request=ambiguous
        with self.assertRaises(OSError):m.sync(self.f,"tv-draft",self.doc,True)
        self.assertEqual(1,len(self.f.writes))
    def test_accepted_rights_stale_reads_then_verified_once(self):
        original=self.f.request
        old=deepcopy(self.f.data[m.APP_PATH])
        stale=2
        delays=[]
        def delayed(method,path,payload=None):
            nonlocal stale
            result=original(method,path,payload)
            if method=="GET" and path==m.APP_PATH and self.f.writes and stale:
                stale-=1
                return deepcopy(old)
            return result
        self.f.request=delayed
        self.assertEqual(1,m.sync(self.f,"rights",self.doc,True,owner=True,sleeper=delays.append))
        self.assertEqual([m.APP_PATH],self.f.writes)
        self.assertEqual([2,4],delays)
        self.assertEqual({},self.f.approved)
        self.assertEqual(0,m.sync(self.f,"rights",self.doc,True,owner=True))

    def test_accepted_patch_timeout_never_repeats_or_advances(self):
        original=self.f.request
        first=next(iter(m.REVIEW_PATHS))
        old=deepcopy(self.f.data[first])
        delays=[]
        def stale(method,path,payload=None):
            result=original(method,path,payload)
            return deepcopy(old) if method=="GET" and path==first and self.f.writes else result
        self.f.request=stale
        with self.assertRaisesRegex(ValueError,"readback timed out"):
            m.sync(self.f,"review-contact",self.doc,True,self.contact,True,sleeper=delays.append)
        self.assertEqual(1,len(self.f.writes))
        self.assertEqual(list(m.READBACK_DELAYS[1:]),delays)
        self.assertEqual({},self.f.approved)

    def test_other_target_blank_to_blank_change_not_accepted(self):
        original=self.f.request
        other=list(m.REVIEW_PATHS)[1]
        def drift(method,path,payload=None):
            result=original(method,path,payload)
            if method=="PATCH":
                self.f.data[other]["attributes"]["contactFirstName"]=""
            return result
        self.f.request=drift
        delays=[]
        with self.assertRaisesRegex(ValueError,"Unexpected readback change"):
            m.sync(self.f,"review-contact",self.doc,True,self.contact,True,sleeper=delays.append)
        self.assertEqual(1,len(self.f.writes))
        self.assertEqual([],delays)

    def test_partial_target_readback_is_not_stale_prestate(self):
        original=self.f.request
        first=next(iter(m.REVIEW_PATHS))
        def partial(method,path,payload=None):
            result=original(method,path,payload)
            if method=="GET" and path==first and self.f.writes:
                result["attributes"]["contactEmail"]=None
            return result
        self.f.request=partial
        delays=[]
        with self.assertRaisesRegex(ValueError,"Unexpected readback change"):
            m.sync(self.f,"review-contact",self.doc,True,self.contact,True,sleeper=delays.append)
        self.assertEqual(1,len(self.f.writes))
        self.assertEqual([],delays)

    def test_permission_failure_after_accepted_patch_not_polled(self):
        original=self.f.request
        def denied(method,path,payload=None):
            if method=="GET" and self.f.writes:
                raise ValueError("Apple metadata HTTP 403")
            return original(method,path,payload)
        self.f.request=denied
        delays=[]
        with self.assertRaisesRegex(ValueError,"HTTP 403"):
            m.sync(self.f,"rights",self.doc,True,owner=True,sleeper=delays.append)
        self.assertEqual(1,len(self.f.writes))
        self.assertEqual([],delays)

    def test_ambiguous_patch_response_not_polled(self):
        original=self.f.request
        def wrong(method,path,payload=None):
            result=original(method,path,payload)
            return {"type":"apps","id":"wrong"} if method=="PATCH" else result
        self.f.request=wrong
        delays=[]
        with self.assertRaisesRegex(ValueError,"acceptance identity uncertain"):
            m.sync(self.f,"rights",self.doc,True,owner=True,sleeper=delays.append)
        self.assertEqual(1,len(self.f.writes))
        self.assertEqual([],delays)

    def test_multiwrite_scope_delayed_then_continue_exact_remaining(self):
        original=self.f.request
        first=next(iter(m.REVIEW_PATHS))
        old=deepcopy(self.f.data[first])
        stale=True
        delays=[]
        def delayed(method,path,payload=None):
            nonlocal stale
            result=original(method,path,payload)
            if method=="GET" and path==first and self.f.writes and stale:
                stale=False
                return deepcopy(old)
            return result
        self.f.request=delayed
        self.assertEqual(3,m.sync(self.f,"review-contact",self.doc,True,self.contact,True,sleeper=delays.append))
        self.assertEqual(3,len(set(self.f.writes)))
        self.assertEqual([2],delays)
        self.assertEqual(0,m.sync(self.f,"review-contact",self.doc,True,self.contact,True))

    def test_api_methods(self):
        for method,path in [("POST","/v1/reviewSubmissions"),("GET","/v1/builds"),("PATCH","/v1/appStoreVersions/other")]:
            with self.assertRaises(ValueError):m.allowed(method,path,None,{})
    def test_bad_preexisting_rating(self):
        self.f.data[m.AGE_PATH]["attributes"]["contests"]="FREQUENT"
        with self.assertRaises(ValueError):m.sync(self.f,"ratings",self.doc,True)
    def test_wrong_review_id(self):
        self.f.data[next(iter(m.REVIEW_PATHS))]["id"]="unexpected"
        with self.assertRaises(ValueError):m.sync(self.f,"review-contact",self.doc,True,self.contact,True)

if __name__=="__main__":unittest.main()
