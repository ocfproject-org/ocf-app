import copy
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from test_capture import fixture_witness
from asset_plan import APP_ID, CATEGORY, FEATURE, PLATFORM, TYPE, BUNDLE, TEAM, SIZES, LOCALES, SCREENS, expected, resolve, make_plan, sha


def fixture_catalog():
    attrs={'features':[{'featureId':FEATURE,'placementPolicies':[{'placementType':TYPE,'groupLimits':[]}]}], 'placementProfileGroups':[], 'displayClasses':[], 'imageSpecs':[], 'placementTypes':[{'placementTypeId':TYPE,'acceptsAssetCategories':[CATEGORY],'specMappings':[]}]}
    dims={'iphone-medium':(1206,2622),'iphone-large':(1320,2868),'ipad-13':(2064,2752),'mac':(1280,800)}
    for slot,(width,height) in dims.items():
        _,platform,family=PLATFORM[slot]; group='fixture-'+slot; spec='spec-'+slot; display='display-'+slot
        attrs['features'][0]['placementPolicies'][0]['groupLimits'].append({'groupIds':[group],'maxCount':10})
        attrs['placementProfileGroups'].append({'placementProfileGroupId':group,'platform':platform,'displayClassId':display})
        attrs['displayClasses'].append({'displayClassId':display,'deviceFamily':family,'screenDimensions':['fixture']})
        attrs['imageSpecs'].append({'specId':spec,'dimensions':dict(minWidth=width,maxWidth=width,minHeight=height,maxHeight=height),'compatiblePlacementTypes':[TYPE],'fileExtensions':['.jpg'],'mimeTypes':['image/jpeg'],'maxFileSize':10000,'alphaAllowed':False})
        attrs['placementTypes'][0]['specMappings'].append({'placementGroupId':group,'specs':[spec]})
    return {'data':[{'type':'appAssetLibraryRefData','id':'fixture','attributes':attrs}]},dims


class PlannerTest(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory(); self.root=Path(self.tmp.name)
        self.cat,self.dims=fixture_catalog()
        self.manifest={'schema':1,'admission_kind':'protected-independent-visual-and-signed-parity','candidates':{},'capture_receipts':{},'selected':[]}
        self.inv={'schema':1,'app_id':APP_ID,'bundle_id':BUNDLE,'library_id':'fixture-library','versions':{}}
        for p in ('ios','macos'):
            candidate={'schema':1,'bundle_id':BUNDLE,'team_id':TEAM,'platform':p,'audience':'APP_STORE_ELIGIBLE','processing_state':'VALID','actual_signed_acceptance_reviewed':True,'simulator_or_mac_parity_reviewed':True,'source':'1'*40,'marketing_version':'0.1.0','release_version':'0.1.0-alpha.999','build':999,'published_release_id':1,'signed_package_sha256':'2'*64,'locale_receipt_sha256':'3'*64,'signed_acceptance_receipt_sha256':'4'*64,'ui_parity_receipt_sha256':'5'*64,'asc_build_id':'fixture-build-'+p,'asc_version_id':'fixture-version-'+p,'mac_category_uti':'public.app-category.healthcare-fitness'}
            self.manifest['candidates'][p]=self.jsonfile('candidate-'+p,candidate)
            self.inv['versions'][p]={'id':candidate['asc_version_id'],'build_id':candidate['asc_build_id'],'version':'0.1.0','state':'PREPARE_FOR_SUBMISSION','build_audience':'APP_STORE_ELIGIBLE','build_processing_state':'VALID','localizations':{l:{'id':p+'-'+l,'locale':l,'version_id':candidate['asc_version_id'],'placements':[]} for l in LOCALES}}
        for slot,dims in self.dims.items():
            c=self.manifest['candidates'][PLATFORM[slot][0]]
            captures=[]; rows=[]
            for name in expected():
                locale=next(l for l in LOCALES if name[4:].startswith(l+'-')); screen=name[5+len(locale):]
                # Stub byte fixtures used only under mocked image decoders. Never images or admission records.
                raw=self.root/(slot+'-'+name+'.png');img=self.root/(slot+'-'+name+'.jpg')
                raw.write_text('synthetic raw: '+slot+name);img.write_text('synthetic jpg: '+slot+name)
                cap={'name':name,'locale':locale,'screen':screen,'width':dims[0],'height':dims[1],'native_sha256':sha(raw),'review_jpeg_sha256':sha(img),'language_witness':fixture_witness(locale,screen)};captures.append(cap)
                if screen=='02-browse':rows.append({'slot':slot,'locale':locale,'screen':screen,'candidate_receipt_sha256':c['sha256'],'image':img.name,'original':raw.name,'sha256':sha(img),'native_sha256':sha(raw),'position':1})
            r={'schema':2,'language_witness_version':1,'initial_language_witness_count':5,'explicit_language_witness_count':40,'capture_complete':True,'review_only':True,'store_upload_allowed':False,'captures':captures,'rejected':[],'slot':slot,'source':'1'*40,'build':999,'release_version':'0.1.0-alpha.999','locale_receipt_sha256':'3'*64,'bundle_id':BUNDLE,'driver_receipt_sha256':'6'*64,'native_binary_sha256':'7'*64,'app_info_sha256':'8'*64,'control':'9'*40}
            rec=self.jsonfile('capture-'+slot,r);self.manifest['capture_receipts'][slot]=rec
            for row in rows:
                row['capture_receipt_sha256']=rec['sha256'];row['visual_acceptance_receipt']=self.jsonfile('visual-'+slot+'-'+row['locale'],{'schema':1,'slot':slot,'locale':row['locale'],'screen':row['screen'],'image_sha256':row['sha256'],'native_sha256':row['native_sha256'],'candidate_receipt_sha256':row['candidate_receipt_sha256'],'capture_receipt_sha256':rec['sha256'],'actual_visual_review_passed':True,'signed_product_parity_passed':True,'ui_parity_receipt_sha256':'5'*64,'signed_package_sha256':'2'*64,'capture_binary_sha256':'7'*64})
                self.manifest['selected'].append(row)

    def tearDown(self): self.tmp.cleanup()

    def jsonfile(self,name,obj):
        p=self.root/(name+'.json');p.write_text(json.dumps(obj));return {'path':p.name,'sha256':sha(p)}

    def plan(self):
        # Geometry checks themselves are covered separately by native capture tests;
        # these unit fixtures isolate request planning from image decoding.
        shape=lambda path:self.dims[next(s for s in self.dims if path.name.startswith(s+'-'))]
        with patch('asset_plan.png_shape',side_effect=shape),patch('asset_plan.jpeg_shape',side_effect=shape):
            return make_plan(self.root,self.manifest,self.cat,self.inv)

    def test_dry_run_current_profile_and_explicit_order(self):
        plan=self.plan(); self.assertFalse(plan['execution_allowed']);self.assertTrue(plan['credential_free']);self.assertEqual(len(plan['assets']),20);self.assertEqual(len(plan['placements']),20);self.assertEqual(len(plan['orders']),20)
        for a in plan['assets']:
            self.assertEqual(a['commit']['data']['attributes'],{'uploaded':True});self.assertNotIn('sourceFileChecksum',json.dumps(a));self.assertTrue(a['placeholder'].startswith('asset:'))
        for p in plan['placements']:
            self.assertEqual(p['body']['data']['attributes']['placementType'],TYPE)
            self.assertTrue(p['body']['data']['attributes']['placementGroup'].startswith('fixture-'))

    def test_independent_platform_does_not_block_other_release(self):
        del self.manifest['candidates']['macos'];del self.manifest['capture_receipts']['mac'];del self.inv['versions']['macos'];self.manifest['selected']=[r for r in self.manifest['selected'] if r['slot']!='mac'];plan=self.plan();self.assertEqual(len(plan['orders']),15);self.assertEqual(set(plan['platform_candidates']),{'ios'})

    def test_refuses_native_review_only_without_independent_admission(self):
        self.manifest['admission_kind']='review-only'
        with self.assertRaisesRegex(ValueError,'Independent protected'):self.plan()

    def test_rejects_old_capture_and_same_locale_fallback_before_placement(self):
        old=self.manifest['capture_receipts']['iphone-medium'];data=json.loads((self.root/old['path']).read_text())
        self.manifest['capture_receipts']['iphone-medium']=self.jsonfile('capture-old',dict(data,schema=1))
        with self.assertRaisesRegex(ValueError,'predates explicit language'):self.plan()
        data['captures'][0]['language_witness']['initial_selected_choice']='device'
        self.manifest['capture_receipts']['iphone-medium']=self.jsonfile('capture-fallback',data)
        with self.assertRaisesRegex(ValueError,'fallback rejected'):self.plan()

    def test_rejects_wrong_or_internal_signed_candidate(self):
        old=self.manifest['candidates']['ios']; data=json.loads((self.root/old['path']).read_text());data['audience']='INTERNAL_ONLY';self.manifest['candidates']['ios']=self.jsonfile('candidate-ios-rejected',data)
        with self.assertRaisesRegex(ValueError,'signed eligible'):self.plan()

    def test_refuses_changed_bytes_and_unreviewed_image(self):
        row=self.manifest['selected'][0]; old=row['visual_acceptance_receipt']; data=json.loads((self.root/old['path']).read_text());data['actual_visual_review_passed']=False;row['visual_acceptance_receipt']=self.jsonfile('visual-rejected',data)
        with self.assertRaisesRegex(ValueError,'visual and product parity'):self.plan()
        row['visual_acceptance_receipt']=old;(self.root/row['image']).write_text('wrong bytes')
        with self.assertRaisesRegex(ValueError,'image bytes changed'):self.plan()

    def test_refuses_incomplete_device_locale_matrix(self):
        self.manifest['selected'].pop()
        with self.assertRaisesRegex(ValueError,'Missing device/locale'):self.plan()

    def test_refuses_ineligible_uneditable_and_existing_placement_preserved(self):
        v=self.inv['versions']['ios'];v['state']='READY_FOR_DISTRIBUTION'
        with self.assertRaisesRegex(ValueError,'not exact editable'):self.plan()
        v['state']='PREPARE_FOR_SUBMISSION';v['localizations']['en-US']['placements']=[{'placementGroup':'fixture-iphone-medium','id':'existing','placementType':'APP_PREVIEW'}]
        plan=self.plan();self.assertTrue(plan['existing_placement_reconcile_required']);self.assertNotIn('DELETE',json.dumps(plan));self.assertFalse(plan['execution_allowed'])

    def test_catalog_missing_or_ambiguous_is_held(self):
        self.assertEqual(resolve(self.cat,'iphone-medium',1206,2622,100)['group'],'fixture-iphone-medium')
        with self.assertRaisesRegex(ValueError,'no unique'):resolve(self.cat,'iphone-medium',1280,800,100)
        attrs=self.cat['data'][0]['attributes'];g=copy.deepcopy(attrs['placementProfileGroups'][0]);g['placementProfileGroupId']='ambiguous';attrs['placementProfileGroups'].append(g)
        attrs['features'][0]['placementPolicies'][0]['groupLimits'][0]['groupIds'].append('ambiguous'); attrs['placementTypes'][0]['specMappings'].append({'placementGroupId':'ambiguous','specs':['spec-iphone-medium']})
        with self.assertRaisesRegex(ValueError,'no unique'):resolve(self.cat,'iphone-medium',1206,2622,100)


if __name__=='__main__': unittest.main()
