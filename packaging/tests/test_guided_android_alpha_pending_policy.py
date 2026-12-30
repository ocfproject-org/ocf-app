# SPDX-License-Identifier: Apache-2.0
"""Synthetic-only source and scope controls; no signing or provider writes."""
import json,tempfile,unittest,sys
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch
from test_guided_android_release_policy import P,raw,hash_,git,write,commit,hosted_fixture
import android_release_abi as ABI

class PendingPolicy(unittest.TestCase):
 def fixture(self,root,mutate=None):
  git(root,'init','-q');git(root,'config','user.name','Synthetic QA');git(root,'config','user.email','qa@example.invalid')
  write(root,'product.txt',b'unchanged\n');write(root,P.MARKER,raw({'schema':1,'activation':'held','qualification':None}));abi_file=root/'packaging/android_release_abi.py';write(root,'packaging/android_release_abi.py',b'# synthetic only\n');held=commit(root,'held source')
  h,_,_=hosted_fixture(held);q={'source':held,'abi_profile':P.PROFILE,'scope':P.sequence.SCOPE,'store_proof':'pending-after-existing-alpha','receipts':{}};rs={}
  for k,checks in P.sequence.CHECKS.items():
   if k=='activation_review':continue
   r={'schema':1,'kind':k,'source':held,'scope':P.SCOPE[k],'abi_profile':P.PROFILE,'checks':{x:True for x in checks},'evidence_sha256':[hash_(k)]}
   if k=='hosted_android':r.update(hosted=h,evidence_sha256=[h[x] for x in ('artifact_sha256','package_receipt_sha256','runtime_receipt_sha256')])
   if k=='play_pre_delivery':r.update(hosted_play={'run_id':100,'job_id':101,'artifact_id':102,'artifact_sha256':hash_('play-art')},evidence_sha256=[hash_('play-art')])
   rs[k]=r
  if mutate:mutate(rs)
  for k,r in rs.items():q['receipts'][k]=P.sha(raw(r));write(root,P.EVIDENCE+k+'.json',raw(r))
  r={'schema':1,'kind':'activation_review','source':held,'scope':P.SCOPE['activation_review'],'abi_profile':P.PROFILE,'checks':{x:True for x in P.sequence.CHECKS['activation_review']},'evidence_sha256':[hash_('review')],'reviewed_receipts':dict(q['receipts']),'control_changes':{}};q['receipts']['activation_review']=P.sha(raw(r));write(root,P.EVIDENCE+'activation_review.json',raw(r));write(root,P.MARKER,raw({'schema':1,'activation':P.PENDING_ACTIVATION,'qualification':q}));write(root,'packaging/android-release-abi-policy.json',raw({'schema':1,'activation':P.PENDING_ACTIVATION,'qualification':{'tv_package_and_regression_review':q['receipts']['tv_remote'],'play_shaped_split_pre_delivery':q['receipts']['play_pre_delivery'],'existing_backup_and_cert_compatibility':q['receipts']['preview_upgrade'],'required_ci':q['receipts']['required_ci'],'reviewed_preview_alpha_activation':q['receipts']['activation_review']}}));candidate=commit(root,'pending test only')
  return held,candidate,SimpleNamespace(__file__=str(abi_file),from_git=lambda *a:P.PROFILE if a[-1]=='preview-alpha-candidates' else 'not-admitted')
 def test_pending_does_not_claim_qualified_store_proof(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);held,source,abi=self.fixture(root)
   with patch.dict(sys.modules,{'android_release_abi':abi}):
    mode,_,records=P.selected(root,source);self.assertEqual(mode,P.PENDING);self.assertNotEqual(mode,P.GUIDED);self.assertNotIn('play_runtime',records);self.assertIn('play_pre_delivery',records);self.assertEqual(P.selected(root,held)[0],P.ORDINARY)
 def test_missing_actual_native_or_other_device_gate_is_rejected(self):
  for kind,key in [('play_pre_delivery','actual_play_shaped_split_install_and_visual_observation'),('tv_remote','exact_tv_package_and_manifest_verified'),('preview_upgrade','existing_package_and_certificate_unchanged'),('preview_upgrade','preview_and_play_backups_restored')]:
   with self.subTest(kind=kind),tempfile.TemporaryDirectory() as d:
    root=Path(d);_,source,abi=self.fixture(root,lambda r:r[kind]['checks'].__setitem__(key,False))
    with patch.dict(sys.modules,{'android_release_abi':abi}):self.assertRaises(ValueError,P.selected,root,source)
 def test_abi_pending_scope_never_defaults_to_wider_profile(self):
  raw_=raw({'schema':1,'activation':'preview-alpha-pending-store','qualification':{k:hash_(k) for k in ABI.PENDING_QUALIFICATION}})
  for scope in ABI.PENDING_SCOPES:self.assertEqual(ABI.profile(raw_,scope),ABI.TRIPLE_PROFILE)
  for scope in (None,'production','fdroid','internal','new-track'):self.assertRaises(ValueError,ABI.profile,raw_,scope)
 def test_pending_marker_cannot_pretend_store_complete(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);_,source,_=self.fixture(root);m=json.loads((root/P.MARKER).read_bytes());m['qualification']['store_proof']='verified';self.assertRaises(ValueError,P.parse_marker,raw(m));m['qualification']['store_proof']='pending-after-existing-alpha';m['qualification']['scope']='production';self.assertRaises(ValueError,P.parse_marker,raw(m))
 def test_normal_release_path_preserves_held_observation_and_scope(self):
  root=Path(__file__).resolve().parents[2];s=(root/'packaging/play/admission.py').read_text();self.assertIn('if guided_mode == guided_android.PENDING:',s);self.assertIn('Existing Alpha pending-store candidate verified; exact post-candidate delivery admission held',s);self.assertIn('guided_mode in (guided.ORDINARY, guided.PENDING)',(root/'packaging/prepare-local-preview-pair.py').read_text())

 def test_exact_reviewed_control_change_uses_unchanged_product_proof(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);held,source,abi=self.fixture(root);rel='packaging/play/admission.py';new=b'# reviewed ordinary control\n';write(root,rel,new);receipt=root/(P.EVIDENCE+'activation_review.json');r=json.loads(receipt.read_bytes());r['control_changes']={rel:{'before':None,'after':P.sha(new)}};receipt.write_bytes(raw(r));digest=P.sha(receipt.read_bytes());marker=root/P.MARKER;m=json.loads(marker.read_bytes());m['qualification']['receipts']['activation_review']=digest;marker.write_bytes(raw(m));ar=root/'packaging/android-release-abi-policy.json';a=json.loads(ar.read_bytes());a['qualification']['reviewed_preview_alpha_activation']=digest;ar.write_bytes(raw(a));source=commit(root,'one verified control change')
   with patch.dict(sys.modules,{'android_release_abi':abi}):self.assertEqual(P.selected(root,source)[0],P.PENDING)
 def test_unreviewed_control_or_product_changes_refused(self):
  for path in ('product.txt','packaging/play/admission.py'):
   with tempfile.TemporaryDirectory() as d:
    root=Path(d);held,source,abi=self.fixture(root);write(root,path,b'tampered\n');source=commit(root,'unreviewed change')
    with patch.dict(sys.modules,{'android_release_abi':abi}):self.assertRaises(ValueError,P.selected,root,source)
 def test_scoped_provider_log_transport_failure_retains_exact_public_bytes(self):
  import gzip
  original=b'original synthetic public provider test log'
  identity={'job_id':101,'supplemental_ui_capture_failure_sha256':P.sha(original)}
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);git(root,'init','-q');git(root,'config','user.name','Synthetic QA');git(root,'config','user.email','qa@example.invalid')
   write(root,P.PLAY_LOG_SNAPSHOT,gzip.compress(original,mtime=0));source=commit(root,'exact log snapshot')
   self.assertEqual(P.reviewed_play_log(root,source,identity,lambda _:None),original)
   self.assertEqual(P.reviewed_play_log(root,source,identity,lambda _:b'different live bytes'),b'different live bytes')
   self.assertRaisesRegex(ValueError,'snapshot bytes differ',P.reviewed_play_log,root,source,{**identity,'supplemental_ui_capture_failure_sha256':hash_('different')},lambda _:None)
   (root/P.PLAY_LOG_SNAPSHOT).unlink();source=commit(root,'missing snapshot');self.assertRaisesRegex(ValueError,'snapshot unavailable',P.reviewed_play_log,root,source,identity,lambda _:None)

 def test_abi_scope_receipts_must_be_exact_same_bytes(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);held,source,abi=self.fixture(root);p=root/'packaging/android-release-abi-policy.json';data=json.loads(p.read_bytes());data['qualification']['tv_package_and_regression_review']=hash_('wrong independent receipt');p.write_bytes(raw(data));source=commit(root,'wrong ABI receipt');
   with patch.dict(sys.modules,{'android_release_abi':abi}):self.assertRaisesRegex(ValueError,'same checked receipt bytes',P.selected,root,source)

if __name__=='__main__':unittest.main()
