# SPDX-License-Identifier: Apache-2.0
import sys
from pathlib import Path

import unittest
import tempfile
from PIL import Image, ImageDraw
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from tv_focus_contrast_witness import locate, screen


RECT = (40, 40, 160, 100)


def images(bg, stroke=None, partial=False, rect=RECT):
    before = Image.new('RGB', (200, 140), bg)
    focused = before.copy()
    if stroke:
        x1,y1,x2,y2 = rect
        draw = ImageDraw.Draw(focused)
        if partial:
            draw.line((x1,y1,x2,y1), fill=stroke, width=3)
        else:
            draw.rectangle((x1-3,y1-3,x2+2,y2+2), outline=stroke, width=3)
    return before, before.copy(), focused, focused.copy()


class ContrastWitnessTest(unittest.TestCase):
    def test_exact_stationary_contrast(self):
        for background, stroke, expected in [
            ('#07111c','#ffde66',True), ('white','#ffde66',False),
            ('white','#07111c',True), ('#07111c',None,False),
        ]:
            with self.subTest(background=background,stroke=stroke):
                self.assertEqual(screen(*images(background,stroke), RECT, 8)['passed'], expected)

    def test_partial_and_motion_do_not_pass(self):
        self.assertFalse(screen(*images('black','white', True), RECT, 8)['passed'])
        a,b,c,d = images('black','white')
        ImageDraw.Draw(d).rectangle(RECT,fill='white')
        self.assertFalse(screen(a,b,c,d,RECT,8)['passed'])

    def test_near_edge_three_sides_visible(self):
        rect = (0,40,120,100)
        self.assertTrue(screen(*images('black','white',rect=rect), rect,8)['passed'])

    def test_input_focus_and_surface_ancestry(self):
        with tempfile.TemporaryDirectory() as tmp:
            xml = Path(tmp)/'ui.xml'
            xml.write_text('<hierarchy><node class="android.webkit.WebView"><node package="test.ocf" text="Posture" focused="true" enabled="true" bounds="[40,40][160,100]"/></node></hierarchy>')
            self.assertEqual(locate(xml,'test.ocf','Posture',True,True),RECT)
            for web,focused in ((False,True),(True,False)):
                with self.assertRaises(ValueError):
                    locate(xml,'test.ocf','Posture',web,focused)
            with self.assertRaises(ValueError):
                locate(xml,'test.ocf','missing',True,True)


if __name__ == '__main__':
    unittest.main()
