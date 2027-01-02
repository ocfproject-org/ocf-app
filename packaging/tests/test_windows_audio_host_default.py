# SPDX-License-Identifier: Apache-2.0
from pathlib import Path
import runpy
import unittest
ROOT=Path(__file__).resolve().parents[2]
M=runpy.run_path(str(ROOT/'packaging/test/verify-windows-guided-held-package.py'))

class AudioHostDefault(unittest.TestCase):
    def test_exact_unavailable_status_is_pending_not_measured(self):
        self.assertEqual(M['audio_admission']({'audioEndpointStatus':'unavailable','silentVisualMonitor':None},True),('pending',None))
        for row,passed in (({'audioEndpointStatus':'unavailable','silentVisualMonitor':None},False),
                           ({'audioEndpointStatus':'unavailable','silentVisualMonitor':{'samples':100,'peak':0,'actualRenderEndpoints':True}},True),
                           ({'audioEndpointStatus':'unknown','silentVisualMonitor':None},True),
                           ({'silentVisualMonitor':None},True)):
            with self.subTest(row=row,passed=passed), self.assertRaises(ValueError):M['audio_admission'](row,passed)

    def test_actual_existing_measurement_limits_unchanged(self):
        row={'samples':50,'peak':0.001,'actualRenderEndpoints':True}
        self.assertEqual(M['audio_admission']({'silentVisualMonitor':row},True),('measured',row))
        for k,v in (('samples',49),('peak',0.0011),('actualRenderEndpoints',False)):
            with self.subTest(k=k,v=v),self.assertRaises(ValueError):M['audio_admission']({'silentVisualMonitor':{**row,k:v}},True)

    def test_pending_keeps_own_artifact_and_never_collects_for_promotion(self):
        workflow=(ROOT/'.github/workflows/app-release-candidates.yml').read_text()
        branch=workflow.split('if($LASTEXITCODE -eq 3){',1)[1].split("if($LASTEXITCODE -ne 0){throw 'Actual ordinary guided runtime failed'}",1)[0]
        self.assertIn('package-visual-runtime-pending-audio.json',branch)
        self.assertIn("'audio-runtime-pending=true'",branch)
        self.assertIn('exit 0',branch)
        self.assertNotIn('collect-ordinary-guided-candidate.py',branch)
        self.assertIn("needs.windows.outputs.audio-runtime-pending != 'true'",workflow)
        self.assertIn("needs.windows.outputs.audio-runtime-pending == 'true' && 'skipped'",workflow)
        self.assertIn('ocf-held-windows-diagnostic-',workflow)
        driver=(ROOT/'packaging/test/windows-guided-ordinary-ui.ps1').read_text()
        self.assertIn("$cause.Message -ceq 'No bounded actual render endpoints: 0'",driver)
        self.assertIn('else{throw}',driver)

if __name__=='__main__':unittest.main()
