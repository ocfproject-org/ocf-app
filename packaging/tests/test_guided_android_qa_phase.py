# SPDX-License-Identifier: Apache-2.0
import sys,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging'))
from guided_android_qa_phase import visible_phases,phase_scroll_gesture,PACKAGE

def n(**kw):
    return {'package':PACKAGE,'_in_web':False,'bounds':'[0,875][900,1552]',**kw}
class PhaseViewport(unittest.TestCase):
    def test_actual_measured_clipped_guide_fixture(self):
        # Exact synthetic runtime's visible panel/guide dimensions at 165.1s.
        rows=[n(**{'class':'android.webkit.WebView','bounds':'[0,656][900,876]','scrollable':'true','_in_web':True}),
              n(**{'class':'android.widget.ScrollView','scrollable':'true'}),
              n(**{'class':'android.view.View','enabled':'false','content-desc':'55%, 2:45','bounds':'[441,848][537,944]'})]
        self.assertEqual(visible_phases(rows),[])
        self.assertEqual(phase_scroll_gesture(rows),(90,1180,90,1450))
        self.assertEqual(visible_phases(rows+[n(text='Let the field circulate')]),['Let the field circulate'])
        self.assertEqual(visible_phases(rows+[n(text='Expand around the body')]),['Expand around the body'])
        self.assertEqual(visible_phases(rows+[n(text='Let the field circulate',_in_web=True)]),[])
        self.assertIsNone(phase_scroll_gesture([rows[0],rows[2]]))
        self.assertIsNone(phase_scroll_gesture(rows+[rows[1]]))
        self.assertIsNone(phase_scroll_gesture([rows[0],rows[1],dict(rows[2],enabled='true')]))
    def test_play_caption_and_scroll_require_actual_selected_package(self):
        # The actual Play screenshot at 165.1/300s visibly showed this phase;
        # semantic rows here are a source-shaped synthetic regression fixture,
        # not a recovered raw accessibility dump.
        play='org.ocfproject.ocf'
        caption=n(package=play,text='Expand around the body',bounds='[294,972][606,1008]')
        panel=n(package=play,**{'class':'android.widget.ScrollView','scrollable':'true'})
        guide=n(package=play,**{'class':'android.view.View','enabled':'false','content-desc':'28%, 2:45','bounds':'[228,1012][324,1108]'})
        rows=[caption,panel,guide]
        self.assertEqual(visible_phases(rows),[]) # Preview default remains isolated
        self.assertIsNone(phase_scroll_gesture(rows))
        self.assertEqual(visible_phases(rows,package=play),['Expand around the body'])
        self.assertEqual(phase_scroll_gesture([panel,guide],package=play),(90,1180,90,1450))
        self.assertEqual(visible_phases(rows+[n(text='Let the field circulate'),dict(caption,_in_web=True,text='Rest at the heart center')],package=play),['Expand around the body'])
        self.assertEqual(visible_phases([dict(caption,bounds='[0,0][0,0]')],package=play),[])
        self.assertEqual(visible_phases([dict(caption,package=PACKAGE)],package=play),[])
        self.assertIsNone(phase_scroll_gesture([panel,dict(guide,package=PACKAGE)],package=play))
        self.assertIsNone(phase_scroll_gesture([dict(panel,_in_web=True),guide],package=play))
        for fn in (visible_phases,phase_scroll_gesture):
            with self.assertRaises(ValueError):fn(rows,package='com.example.foreign')

    def test_runner_still_requires_actual_clocks_and_expected_phase(self):
        s=(ROOT/'packaging/guided-android-runtime-qa.py').read_text()
        for token in ('followed_audio_clock(items, pace_seconds)', 'if phase in visible:',
                      'if not visible and scrolls<2:', 'phase_scroll_gesture(items, package=PACKAGE)',
                      'visible_phases(items, package=PACKAGE)',
                      'abs(clock[0]/300-.55) <= .05', "verify_followed_phase(600, 'Expand around the body')",
                      "verify_followed_phase(300, 'Let the field circulate')", 'Saved selection not restored:'):
            self.assertIn(token,s)
if __name__=='__main__':unittest.main()
