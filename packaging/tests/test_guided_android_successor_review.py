# SPDX-License-Identifier: Apache-2.0
"""Exact scoped successor controls; no provider mutation or signing."""
import copy,json,tempfile,unittest,sys
from pathlib import Path
from unittest.mock import patch
from test_guided_android_release_policy import P,raw,write,commit
import test_guided_android_alpha_pending_policy as pending

class SuccessorReview(unittest.TestCase):
    def setup_fixture(self, root):
        _,base,abi=pending.PendingPolicy().fixture(root)
        for name in P.SUCCESSOR_PRODUCT_PATHS:write(root,name,b'exact reviewed patch\n')
        product=commit(root,'reviewed TV focus product source')
        for name in P.SUCCESSOR_CONTROL_PATHS:write(root,name,b'exact review control\n')
        control=commit(root,'source-only controls')
        r={'schema':1,'scope':P.sequence.SCOPE,'base':base,'reviewed_product':product,'product_changes':P.changed_bytes(root,base,product),'control_changes':P.changed_bytes(root,product,control),'ci':{'ui':101,'docs':102}}
        write(root,P.SUCCESSOR,raw(r));source=commit(root,'exact successor review')
        return base,product,source,abi,r

    def test_exact_successor_retains_pending_and_original_receipts(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);base,product,source,abi,r=self.setup_fixture(root)
            with patch.dict(sys.modules,{'android_release_abi':abi}):
                mode,marker,records=P.selected(root,source)
                self.assertEqual(mode,P.PENDING);self.assertEqual(marker,P.blob(root,base,P.MARKER));self.assertEqual(records['successor'],r)
                self.assertRaises(ValueError,P.selected,root,product)
                self.assertNotIn('play_runtime',records)
                write(root,'lib/unreviewed.dart',b'new code');bad=commit(root,'unreviewed source');self.assertRaises(ValueError,P.selected,root,bad)

    def test_changed_product_or_control_review_refused(self):
        for field in ('product_changes','control_changes'):
            with tempfile.TemporaryDirectory() as d:
                root=Path(d);base,product,source,abi,r=self.setup_fixture(root)
                r[field][next(iter(r[field]))]['after']='0'*64;write(root,P.SUCCESSOR,raw(r));bad=commit(root,'wrong hash')
                with patch.dict(sys.modules,{'android_release_abi':abi}):self.assertRaises(ValueError,P.selected,root,bad)

    def test_live_exact_ci_requires_both_completed_successful_jobs(self):
        source='a'*40;r={'successor':{'reviewed_product':source,'ci':{'ui':101,'docs':102}}}; rows={}
        for run,path,names in [(101,'.github/workflows/app-ui-regression.yml',['Flutter analysis and Linux widget regression','Measured Visualizer regressions']),(102,'.github/workflows/app-feature-docs.yml',['Check feature documentation and screenshot links'])]:
            prefix=f'actions/runs/{run}/attempts/1'; rows[prefix]={'id':run,'run_attempt':1,'path':path,'event':'push','head_branch':'main','head_sha':source,'status':'completed','conclusion':'success','repository':{'full_name':P.REPO},'head_repository':{'full_name':P.REPO}}
            rows[prefix+'/jobs?per_page=100']={'total_count':len(names),'jobs':[{'name':n,'run_id':run,'run_attempt':1,'head_sha':source,'status':'completed','conclusion':'success'} for n in names]}
        P.verify_successor_ci(r,lambda k:rows[k]);P.verify_successor_ci({},lambda k: self.fail('historical proof should not fetch successor CI'))
        for change in ('in_progress','wrong_sha','incomplete_jobs','failed_job'):
            bad=copy.deepcopy(rows);prefix='actions/runs/101/attempts/1';jobs=bad[prefix+'/jobs?per_page=100']
            if change=='in_progress':bad[prefix]['status']='in_progress'
            if change=='wrong_sha':bad[prefix]['head_sha']='b'*40
            if change=='incomplete_jobs':jobs['jobs'].pop()
            if change=='failed_job':jobs['jobs'][0]['conclusion']='failure'
            self.assertRaises(ValueError,P.verify_successor_ci,r,lambda k:bad[k])

if __name__=='__main__':unittest.main()
