# SPDX-License-Identifier: Apache-2.0
from pathlib import Path
import sys
import unittest
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging'))
from guided_android_qa_home import actual_home, close_launcher_anr, TITLE, PACKAGE

def title(text=TITLE):
    return {'text':text,'package':'android','resource-id':'android:id/alertTitle',
            'class':'android.widget.TextView','enabled':'true'}
def close():
    return {'text':'Close app','package':'android','resource-id':'android:id/aerr_close',
            'class':'android.widget.Button','enabled':'true','clickable':'true'}
class HomeGuard(unittest.TestCase):
    def test_exact_observed_system_dialog_only(self):
        button=close()
        self.assertIs(close_launcher_anr([title(),button]),button)
        self.assertIsNone(close_launcher_anr([dict(title(),package=PACKAGE),button]))
        self.assertIsNone(close_launcher_anr([title('Permission required'),button]))
        for rows in ([title("OCF isn't responding"),button], [title(),title(),button],
                     [title(),dict(button,package=PACKAGE)],[title(),dict(button,enabled='false')],
                     [title(),dict(button,clickable='false')],[title(),button,button],
                     [title(),dict(button,**{'resource-id':'android:id/aerr_wait'})]):
            with self.subTest(rows=rows),self.assertRaises(AssertionError):
                close_launcher_anr(rows)
    def test_real_app_semantics_required(self):
        row={'package':PACKAGE,'enabled':'true','content-desc':'Visual practice'}
        self.assertTrue(actual_home([row]))
        self.assertTrue(actual_home([dict(row,package='org.ocfproject.ocf')],package='org.ocfproject.ocf'))
        self.assertFalse(actual_home([row],package='org.ocfproject.ocf'))
        self.assertFalse(actual_home([dict(row,package='android')]))
        self.assertFalse(actual_home([dict(row,enabled='false')]))
        self.assertFalse(actual_home([dict(row,**{'content-desc':'Open Visual practice later'})]))
    def test_runner_remains_bounded_owned_and_preserves_product_assertions(self):
        s=(ROOT/'packaging/guided-android-runtime-qa.py').read_text()
        for token in ('if launcher_anr_recovered:', 'launcher_anr_recovered=True',
                     "capture('owned-guest-pixel-launcher-anr')", 'own()',
                     'actual_home(rows, package=PACKAGE)','until = time.monotonic() + 90',
                     "tap('Visual practice')", "find('Detailed 3D',timeout=60)",
                     'verify_followed_phase(600', 'verify_followed_phase(300',
                     'Saved selection not restored:', 'runtime-receipt.txt'):
            self.assertIn(token,s)
if __name__=='__main__':unittest.main()
