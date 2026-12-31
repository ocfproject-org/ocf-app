# SPDX-License-Identifier: Apache-2.0
import importlib.util
from pathlib import Path
import tempfile
import json
import re
import subprocess
import sys
import unittest

HERE=Path(__file__).resolve().parent
S=importlib.util.spec_from_file_location('capture',HERE/'capture-proof-progress.py')
M=importlib.util.module_from_spec(S);S.loader.exec_module(M)
SOURCE='a'*40


def fixture(stage='catalog',mode='first',ordinal=1,accepted=1,phase='select'):
    counts={k:0 for k in M.TIMING_CAPS}
    if stage=='catalog':
        counts={'selection':accepted,'pcm':accepted*8,'frame':accepted*3,'selectionState':accepted}
        if phase in ('select','pcm','frame'):counts['frame']+=1
        if phase in ('pcm','frame'):
            counts['selection']+=1;counts['selectionState']+=1;counts['frame']+=1
        if phase=='frame':counts['pcm']+=8
    elif stage=='first-receipt':counts=M.TIMING_CAPS
    return {'schema':2,'source':SOURCE,'mode':mode,'stage':stage,'step':5,'elapsedMs':400,
            'ordinal':ordinal,'accepted':accepted,'catalogPhase':phase,'runtimeQualified':False,
            'catalogTiming':{k:[v,0,v,0,0,0,0,0,0] for k,v in counts.items()}}


class CaptureProgressTest(unittest.TestCase):
    def test_terminal_failure_checkpoint_retained_without_copying_raw(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'tmp').mkdir();path=root/'tmp'/M.NAME
            path.write_text(json.dumps(fixture()))
            row=M.capture(root,SOURCE,'first',1)
            self.assertEqual(row['state'],'verified-diagnostic');self.assertEqual(row['checkpoint']['ordinal'],1)
            self.assertFalse(row['native_runtime_qualified']);self.assertTrue(path.exists())
            self.assertNotIn(str(root),json.dumps(row))

    def test_absent_invalid_or_other_source_is_unknown(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'tmp').mkdir();path=root/'tmp'/M.NAME
            self.assertEqual(M.capture(root,SOURCE,'first',1)['state'],'absent')
            for invalid in ({**fixture(),'source':'b'*40},{**fixture(),'privatePath':'/private/user'},
                            {**fixture(),'runtimeQualified':True},{**fixture(),'accepted':2},
                            {**fixture(),'mode':'cold'},{**fixture(),'stage':None}):
                path.write_text(json.dumps(invalid));row=M.capture(root,SOURCE,'first',1)
                self.assertEqual(row['state'],'invalid');self.assertIsNone(row['checkpoint'])
                self.assertNotIn('private',json.dumps(row))

    def test_timing_requires_exact_persisted_counts_and_bounded_values(self):
        row=fixture(ordinal=131,accepted=131,phase='pcm')
        self.assertEqual(M.validate(row,SOURCE,'first')['catalogTiming']['pcm'][0],1048)
        for phase, values in [('pcm',[1049,0,1049,0,0,0,0,0,0]),
                              ('pcm',[1048,1000000000,1048,0,0,0,0,0,0]),
                              ('frame',[395,0,395,0,0,0,0,0,1]),
                              ('selectionState',[True,0,1,0,0,0,0,0,0]),
                              ('selection',[132,0,0,132,0,0,0,0,0])]:
            invalid=fixture(ordinal=131,accepted=131,phase='pcm')
            invalid['catalogTiming'][phase]=values
            with self.assertRaises(ValueError):M.validate(invalid,SOURCE,'first')
        final=fixture(stage='first-receipt',ordinal=None,accepted=None,phase=None)
        self.assertEqual(M.validate(final,SOURCE,'first')['catalogTiming']['pcm'][0],4416)
        final['catalogTiming']['pcm']=[0]*9
        with self.assertRaises(ValueError):M.validate(final,SOURCE,'first')

    def test_sample_checkpoint_requires_exact_scope_and_timing_counts(self):
        row=fixture(ordinal=21,accepted=2,phase='pcm')
        row['catalogScope']='representative'
        self.assertEqual(M.validate(row,SOURCE,'first',catalog_scope='representative'),row)
        with self.assertRaises(ValueError):M.validate(row,SOURCE,'first')
        with self.assertRaises(ValueError):M.validate({**row,'ordinal':22},SOURCE,'first',catalog_scope='representative')
        final=fixture(stage='first-receipt',ordinal=None,accepted=None,phase=None)
        final['catalogScope']='representative'
        for k,v in {'selection':21,'pcm':168,'frame':63,'selectionState':21}.items():
            final['catalogTiming'][k]=[v,0,v,0,0,0,0,0,0]
        self.assertEqual(M.validate(final,SOURCE,'first',catalog_scope='representative'),final)
        with self.assertRaises(ValueError):M.validate(final,SOURCE,'first',continuous_intel=True,catalog_scope='representative')

    def test_long_first_capture_bound_does_not_apply_to_default_or_other_phases(self):
        row=fixture(ordinal=131,accepted=131,phase='pcm')
        row['elapsedMs']=4000000
        with self.assertRaises(ValueError):M.validate(row,SOURCE,'first')
        self.assertEqual(M.validate(row,SOURCE,'first',continuous_intel=True),row)
        row['elapsedMs']=5520001
        with self.assertRaises(ValueError):M.validate(row,SOURCE,'first',continuous_intel=True)
        cold=fixture(stage='cold-receipt',mode='cold',ordinal=None,accepted=None,phase=None)
        with self.assertRaises(ValueError):M.validate(cold,SOURCE,'cold',continuous_intel=True)
        self.assertEqual(M.validate(cold,SOURCE,'cold'),cold)

    def test_symlink_refused_without_following_or_unlinking(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'tmp').mkdir();target=root/'other';target.write_text('private')
            path=root/'tmp'/M.NAME;path.symlink_to(target)
            self.assertEqual(M.capture(root,SOURCE,'first',1)['state'],'invalid')
            self.assertTrue(path.is_symlink());self.assertEqual(target.read_text(),'private')

    def test_dart_and_host_stage_contracts_match_and_original_gates_remain(self):
        root=HERE.parents[1]
        writer=(root/'test/support/projectm_proof_progress.dart').read_text()
        stages=writer.split('const projectmProgressStages = {',1)[1].split('};',1)[0]
        self.assertEqual(set(re.findall(r"'([a-z-]+)'",stages)),M.STAGES)
        self.assertIn(M.NAME,writer)
        route=(HERE/'product-route.dart.in').read_text()
        for marker in ('expect(rendered, catalogOrder.length)',"expect(verifiedPack['proofTextureCount'], 67)",
                       'greaterThan(selectedSequence)','greaterThan(beforePCM)',
                       'real changing presented native pixels','cold exact 552/67 cache'):
            self.assertIn(marker,route)
        driver=(HERE/'bounded-drive.py').read_text()
        self.assertIn("default=240",driver);self.assertIn("default=1140",driver)
        for name in ('ios-projectm-intel-diagnostic.yml','ios-projectm-product-proof.yml'):
            wf=(root/'.github/workflows'/name).read_text()
            if name=='ios-projectm-intel-diagnostic.yml':
                self.assertIn('cli_seconds=900',wf);self.assertIn('--timeout="$cli_seconds"',wf)
            else:self.assertIn('--timeout=900',wf)
            self.assertIn('--start-paused',wf)
            self.assertIn('if [[ "$drive_status" != 0 ]]; then exit "$drive_status"; fi',wf)

    def test_zero_driver_exit_requires_exact_final_stage_and_consumes_file(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'tmp').mkdir();path=root/'tmp'/M.NAME
            def invoke():
                output=root/('out'+str(len(list(root.glob('out*'))))+'.json')
                r=subprocess.run([sys.executable,str(HERE/'capture-proof-progress.py'),'--container',str(root),
                   '--source',SOURCE,'--phase','first','--driver-exit','0','--output',str(output)],capture_output=True)
                return r.returncode,json.loads(output.read_text())
            rc,row=invoke();self.assertNotEqual(rc,0);self.assertEqual(row['state'],'absent')
            path.write_text(json.dumps(fixture()));rc,row=invoke();self.assertNotEqual(rc,0);self.assertFalse(path.exists())
            path.write_text(json.dumps(fixture(stage='first-receipt',ordinal=None,accepted=None,phase=None)))
            rc,row=invoke();self.assertEqual(rc,0);self.assertFalse(path.exists());self.assertFalse(row['native_runtime_qualified'])

if __name__=='__main__':unittest.main()
