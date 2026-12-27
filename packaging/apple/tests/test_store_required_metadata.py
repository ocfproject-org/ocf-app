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
            m.AGE_PATH:row("ageRatingDeclarations",self.uuid(),{**dict.fromkeys(m.RATINGS), "ageRatingOverrideV2":"NONE","kidsAgeBand":None}),
        }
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
