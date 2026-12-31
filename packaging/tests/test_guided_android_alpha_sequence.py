import copy,json,hashlib,unittest,io,zipfile
import guided_android_alpha_sequence as m

def pack(o):return json.dumps(o,sort_keys=True,separators=(",",":")).encode()
def sample():
 receipts={};source="a"*40
 for i,(kind,checks) in enumerate(m.CHECKS.items(),1):
  r={"schema":1,"kind":kind,"source":source,"abi_profile":m.PROFILE,"checks":{k:True for k in checks},"evidence_sha256":[hashlib.sha256(kind.encode()).hexdigest()]}
  if kind=="activation_review":r["reviewed_receipts"]={k:m.sha(v) for k,v in receipts.items()}
  receipts[kind]=pack(r)
 marker={"schema":1,"phase":"pre-delivery-reviewed","scope":m.SCOPE,"source":source,"abi_profile":m.PROFILE,"receipts":{k:m.sha(v) for k,v in receipts.items()},"store_proof":"pending-after-existing-alpha"}
 return marker,receipts

def prepare():
 q,rs=sample();p=m.preflight(pack(q),rs);a={"schema":1,"source":p["source"],"preflight_sha256":p["preflight_sha256"],"package":m.PACKAGE,"track":m.TRACK,"version_code":356,"unsigned_aab_sha256":"b"*64,"artifact_sha256":"c"*64,"signed_upload_sha256":"d"*64,"release_id":10,"run_id":20,"run_attempt":1,"verified_existing_protected_writer":True};alpha=m.bind_existing_alpha(p,pack(a));post={"schema":1,"source":alpha["source"],"alpha_artifact_sha256":alpha["alpha_artifact_sha256"],"version_code":alpha["version_code"],"signed_upload_sha256":alpha["signed_upload_sha256"],"package":m.PACKAGE,"track":m.TRACK,"google_signed_certificate_sha256":"e"*64,"installed_split_receipt_sha256":"f"*64,"provider_readback_receipt_sha256":"1"*64,"checks":{k:True for k in m.STORE_CHECKS}};return p,a,alpha,post

class Sequence(unittest.TestCase):
 def test_valid_never_authorizes_publication(self):
  p,a,alpha,post=prepare();done=m.verify_google_signed(alpha,pack(post));self.assertEqual(done["store_proof"],"verified-existing-alpha");self.assertFalse(done["wider_release_authorized"]);self.assertFalse(done["publication_authorized"])
 def test_missing_approval_and_receipt(self):
  q,rs=sample();rs.pop("tv_remote");q["receipts"].pop("tv_remote");self.assertRaises(ValueError,m.preflight,pack(q),rs)
 def test_unchanged_full_gate_not_disguised(self):
  q,rs=sample();q["phase"]="qualified";self.assertRaises(ValueError,m.preflight,pack(q),rs)
 def test_wrong_channel_and_preclaims_store(self):
  for k,v in [("scope","production"),("store_proof","verified"),("abi_profile","arm64-x64")]:
   q,rs=sample();q[k]=v
   with self.subTest(k=k):self.assertRaises(ValueError,m.preflight,pack(q),rs)
 def test_precise_other_gate_false(self):
  for kind in m.CHECKS:
   q,rs=sample();r=m.decode(rs[kind]);r["checks"][next(iter(r["checks"]))]=False;rs[kind]=pack(r);q["receipts"][kind]=m.sha(rs[kind]);
   with self.subTest(kind=kind):self.assertRaises(ValueError,m.preflight,pack(q),rs)
 def test_reused_evidence_rejected(self):
  q,rs=sample();k="preview_upgrade";r=m.decode(rs[k]);r["evidence_sha256"]=m.decode(rs["tv_remote"])["evidence_sha256"];rs[k]=pack(r);q["receipts"][k]=m.sha(rs[k]);self.assertRaises(ValueError,m.preflight,pack(q),rs)
 def test_wrong_or_new_track_and_artifact(self):
  p,a,_,_=prepare()
  for k,v in [("track","production"),("track","internal"),("track","draft"),("package","org.ocfproject.ocf.other"),("source","b"*40),("verified_existing_protected_writer",False),("run_attempt",2),("preflight_sha256","b"*64)]:
   q={**a,k:v};self.assertRaises(ValueError,m.bind_existing_alpha,p,pack(q))
 def test_pending_cannot_be_postverified_without_source_and_receipt(self):
  _,_,a,p=prepare()
  for k,v in [("version_code",357),("source","b"*40),("signed_upload_sha256","e"*64),("track","production"),("installed_split_receipt_sha256","0"*64),("alpha_artifact_sha256","1"*64),("google_signed_certificate_sha256","f"*64)]:
   q={**p,k:v};self.assertRaises(ValueError,m.verify_google_signed,a,pack(q))
 def test_actual_signed_not_synthetic(self):
  _,_,a,p=prepare();p["checks"]["actual_google_signed_copy"]=False;self.assertRaises(ValueError,m.verify_google_signed,a,pack(p))
 def test_store_proof_never_wider_direct(self):
  _,_,a,p=prepare();p["wider_release_authorized"]=True;self.assertRaises(ValueError,m.verify_google_signed,a,pack(p))

class ActualArtifact(unittest.TestCase):
 def fixture(self,mutate=None):
  source='a'*40;aab='b'*64;sig='c'*64;splits=['d'*64,'e'*64];members={}
  rows={"package-receipt.json":{"source":source,"mode":"play","package":m.PACKAGE,"version_code":990022,"unsigned_package_verified":True,"direct_installer":False,"unsigned_package_sha256":aab,"native_libraries":{f"base/lib/{a}/libocf_engine.so":"1"*64 for a in ("armeabi-v7a","arm64-v8a","x86_64")}},"static-split-receipt.json":{"source":source,"mode":"play","unsigned_package_sha256":aab,"synthetic_static_splits_verified":True,"checked_cases":[f"api{sdk}-{a}" for sdk in (24,36) for a in ("armeabi-v7a","arm64-v8a","x86_64")],"rejected_cases":["api23-arm64-v8a","api23-armeabi-v7a"]},"play-split-install-receipt.json":{"unsigned_aab_sha256":aab,"installed_split_bytes_verified":True,"package":m.PACKAGE,"abi":"x86_64","signer_sha256":sig,"installed_split_sha256":splits},"play-split-version-receipt.json":{"unsigned_aab_sha256":aab,"signer_sha256":sig,"verified_before_install":True,"split_count":2,"rows":[{"verified":True,"apk_sha256":x} for x in splits]}}
  if mutate:mutate(rows)
  members.update({name:pack(row) for name,row in rows.items()});members['play-runtime-receipt.txt']=b'Actual installed disposable API35 x64 Android Play-shaped synthetic split set. Native WebView phase pixel delta 1.101. Self-paced visual phase binding and synthetic three-lane shared audio clock tested; no protected recording, speech alignment, physical audio, TV or release claim.\n'
  summary={"source":source,"mode":"play","status":"success","collection_errors":[],"unsigned_package_verified":True,"synthetic_static_splits_verified":True,"synthetic_installed_runtime_verified":True,"physical_runtime_verified":False,"production_signer_verified":False,"store_delivery_verified":False,"publication_authorized":False,"retained":{k:m.sha(v) for k,v in members.items()}};members['qualification-summary.json']=pack(summary);buf=io.BytesIO()
  with zipfile.ZipFile(buf,'w') as z:
   for name,data in members.items():z.writestr(name,data)
  raw=buf.getvalue();identity={"run_id":10,"job_id":12,"artifact_id":20,"artifact_sha256":m.sha(raw)};repo={'full_name':m.REPO};info={'id':10,'run_attempt':1,'path':m.PLAY_WORKFLOW,'event':'pull_request','head_sha':source,'status':'completed','conclusion':'success','repository':repo,'head_repository':repo};jobs=[{'name':name,'id':11+i,'head_sha':source,'run_id':10,'run_attempt':1,'conclusion':'success'} for i,name in enumerate(['route','package-qa (play)','package-qa (armv7)','package-qa (arm64)','package-qa (x64)'])];art={'id':20,'name':m.PLAY_ARTIFACT,'expired':False,'digest':'sha256:'+m.sha(raw),'size_in_bytes':len(raw),'workflow_run':{'id':10,'head_sha':source}};meta={'actions/runs/10/attempts/1':info,'actions/runs/10/attempts/1/jobs?per_page=100':{'total_count':len(jobs),'jobs':jobs},'actions/artifacts/20':art};return source,identity,meta,raw
 def partial_fixture(self):
  source,x,meta,raw=self.fixture();log=b"node=wait_doc(filename,timeout=8)\nAssertionError: b'cat: /sdcard/ocf-guided-qa.xml: No such file or directory\\n'\n";x['supplemental_ui_capture_failure_sha256']=m.sha(log)
  with zipfile.ZipFile(io.BytesIO(raw)) as z:members={n:z.read(n) for n in z.namelist() if n!='play-runtime-receipt.txt'}
  summary=m.decode(members.pop('qualification-summary.json'));summary['status']='failure';summary['synthetic_installed_runtime_verified']=False
  for name in ('ordinary-module-menu.png','detailed-energy-heart.png','detailed-energy-retained.png','detailed-rebal.png','appearance-saved.png','failure-screen.png'):members[name]=b'\x89PNG\r\n\x1a\n'+b'x'*150
  summary['retained']={n:m.sha(b) for n,b in members.items()};members['qualification-summary.json']=pack(summary);buf=io.BytesIO()
  with zipfile.ZipFile(buf,'w') as z:
   for name,b in members.items():z.writestr(name,b)
  raw=buf.getvalue();x['artifact_sha256']=m.sha(raw);meta['actions/runs/10/attempts/1']['conclusion']='failure';job=next(r for r in meta['actions/runs/10/attempts/1/jobs?per_page=100']['jobs'] if r['name']=='package-qa (play)');job['conclusion']='failure';job['steps']=[{'name':'Actual held unsigned package proof and independent static split matrix','conclusion':'success'},{'name':'Fresh scoped PR metadata before Play guest','conclusion':'success'},{'name':'Actual installed offline Play-shaped guided split practice','conclusion':'failure'}];meta['actions/artifacts/20'].update(digest='sha256:'+m.sha(raw),size_in_bytes=len(raw));return source,x,meta,raw,log
 def test_reviewed_supplemental_capture_failure_never_claims_full_runtime(self):
  source,x,meta,raw,log=self.partial_fixture();p=m.verify_play_shaped_artifact(source,x,meta.__getitem__,lambda _:raw,lambda _:log);self.assertTrue(p['actual_play_shaped_split_install_and_visual_observation']);self.assertFalse(p['actual_play_shaped_runtime']);self.assertFalse(p['publication_authorized']);self.assertFalse(p['actual_store_identity_split_runtime'])
 def test_partial_requires_exact_log_and_package_job(self):
  source,x,meta,raw,log=self.partial_fixture();self.assertRaises(ValueError,m.verify_play_shaped_artifact,source,x,meta.__getitem__,lambda _:raw,lambda _:b'wrong');job=next(r for r in meta['actions/runs/10/attempts/1/jobs?per_page=100']['jobs'] if r['name']=='package-qa (play)');job['steps'][0]['conclusion']='failure';self.assertRaises(ValueError,m.verify_play_shaped_artifact,source,x,meta.__getitem__,lambda _:raw,lambda _:log)
 def test_actual_fixture_type_cannot_claim_store(self):
  source,x,meta,b=self.fixture();p=m.verify_play_shaped_artifact(source,x,meta.__getitem__,lambda _:b);self.assertTrue(p['actual_play_shaped_runtime']);self.assertFalse(p['actual_store_identity_split_runtime']);self.assertFalse(p['publication_authorized'])
 def test_wrong_provider_status_and_expiry(self):
  source,x,meta,b=self.fixture();meta['actions/runs/10/attempts/1']['conclusion']='failure';self.assertRaises(ValueError,m.verify_play_shaped_artifact,source,x,meta.__getitem__,lambda _:b)
  source,x,meta,b=self.fixture();meta['actions/artifacts/20']['expired']=True;self.assertRaises(ValueError,m.verify_play_shaped_artifact,source,x,meta.__getitem__,lambda _:b)
 def test_one_abi_job_missing_or_wrong_source(self):
  source,x,meta,b=self.fixture();meta['actions/runs/10/attempts/1/jobs?per_page=100']['jobs'].pop();self.assertRaises(ValueError,m.verify_play_shaped_artifact,source,x,meta.__getitem__,lambda _:b)
  source,x,meta,b=self.fixture();self.assertRaises(ValueError,m.verify_play_shaped_artifact,'f'*40,x,meta.__getitem__,lambda _:b)
 def test_actual_bytes_and_split_signer_not_changed(self):
  source,x,meta,b=self.fixture();self.assertRaises(ValueError,m.verify_play_shaped_artifact,source,x,meta.__getitem__,lambda _:b+b'bad')
  source,x,meta,b=self.fixture(lambda r:r['play-split-version-receipt.json'].update(signer_sha256='f'*64));self.assertRaises(ValueError,m.verify_play_shaped_artifact,source,x,meta.__getitem__,lambda _:b)
 def test_missing_static_case_and_wrong_package(self):
  source,x,meta,b=self.fixture(lambda r:r['static-split-receipt.json']['checked_cases'].pop());self.assertRaises(ValueError,m.verify_play_shaped_artifact,source,x,meta.__getitem__,lambda _:b)
  source,x,meta,b=self.fixture(lambda r:r['package-receipt.json'].update(package='org.ocfproject.ocf.preview'));self.assertRaises(ValueError,m.verify_play_shaped_artifact,source,x,meta.__getitem__,lambda _:b)

if __name__=="__main__":unittest.main()


class ProtectedCommitBindingTests(unittest.TestCase):
 def fixture(self):
  marker,receipts=sample(); pre=m.preflight(pack(marker),receipts)
  c={"source":pre["source"],"control_source":pre["source"],"delivery_scope":"ordinary","android_abi_profile":m.PROFILE,"version":"0.1.0-alpha.356","tag":"v0.1.0-alpha.356","build":356,"run_id":77,"release_id":88,"artifact_id":99,"artifact_sha256":"1"*64,"unsigned_sha256":"2"*64,"public_notes_sha256":"3"*64,"bundled_notes_sha256":"4"*64,"localized_release_notes_sha256":"5"*64}
  o={**c,"scope":"held-guided-play-unsigned-observation-only","abi_profile":m.PROFILE,"run_attempt":1,"publication_authorized":False,"signed":None}
  digest="6"*64; provider={"package":m.PACKAGE,"track":m.TRACK,"version":c["version"],"build":c["build"],"signed_sha256":digest,"notes_sha256":c["localized_release_notes_sha256"],"commit_accepted":True,"commit_accepted_at_utc":"2026-12-30T17:00:00Z"}
  return pre,c,o,digest,provider
 def test_exact_accepted_commit_is_still_pending_store(self):
  raw,post=m.bind_protected_alpha_commit(*self.fixture());self.assertEqual(post["alpha_artifact_sha256"],m.sha(raw));self.assertEqual(post["store_proof"],"pending-after-existing-alpha");self.assertFalse(post["publication_authorized"]);self.assertFalse(post["wider_release_authorized"])
 def test_wrong_source_or_original_bytes(self):
  for index,key,value in ((1,"control_source","f"*40),(2,"artifact_sha256","f"*64),(2,"run_attempt",2),(2,"signed","f"*64)):
   args=list(self.fixture());args[index][key]=value;self.assertRaises(ValueError,m.bind_protected_alpha_commit,*args)
 def test_wrong_provider_or_signed_notes(self):
  for key,val in (("track","production"),("signed_sha256","f"*64),("notes_sha256","f"*64),("commit_accepted",False),("build",355)):
   args=list(self.fixture());args[4][key]=val;self.assertRaises(ValueError,m.bind_protected_alpha_commit,*args)
 def test_signed_digest_not_just_unsigned_or_empty(self):
  args=list(self.fixture());args[3]=args[1]["unsigned_sha256"];args[4]["signed_sha256"]=args[3];self.assertRaises(ValueError,m.bind_protected_alpha_commit,*args)
