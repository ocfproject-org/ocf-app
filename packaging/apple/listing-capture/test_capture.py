import importlib.util
from pathlib import Path
import struct
import tempfile
import unittest

spec=importlib.util.spec_from_file_location('capture',Path(__file__).with_name('capture.py'))
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)

class CaptureTests(unittest.TestCase):
    def test_exact_storyboard(self):
        seq=m.expected();self.assertEqual(len(seq),40);self.assertEqual(len(set(seq)),40)
        self.assertEqual(seq[0],'001-en-US-01-play')
        self.assertEqual(seq[-1],'040-zh-Hans-08-settings')
    def test_native_family_no_resizing(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'png'
            def header(w,h): p.write_bytes(b'\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR'+struct.pack('>II',w,h))
            for slot, shape in [('iphone-medium',(1206,2622)),('iphone-large',(1320,2868)),('ipad-13',(2064,2752)),('mac',(2560,1600))]:
                header(*shape); self.assertEqual(m.check_native_shape(p,slot),shape)
            header(1206,2622)
            with self.assertRaisesRegex(ValueError,'wrong dimensions'): m.check_native_shape(p,'iphone-large')
            p.write_bytes(b'bad')
            with self.assertRaisesRegex(ValueError,'header invalid'): m.png_shape(p)
    def test_choose_exact_device_family(self):
        data={'runtimes':[{'identifier':'com.apple.CoreSimulator.SimRuntime.iOS-26-5','isAvailable':True}], 'devicetypes':[{'identifier':'iphone-medium','name':'iPhone 17 Pro'}, {'identifier':'iphone-large','name':'iPhone 17 Pro Max'},{'identifier':'ipad-13','name':'iPad Pro 13-inch (M5)'}]}
        self.assertEqual(m.choose_sim(data,'iphone-medium')[0],'iphone-medium')
        self.assertEqual(m.choose_sim(data,'iphone-large')[0],'iphone-large')
        self.assertEqual(m.choose_sim(data,'ipad-13')[0],'ipad-13')
        data['devicetypes']=[]
        with self.assertRaisesRegex(ValueError,'No required'): m.choose_sim(data,'iphone-large')

if __name__=='__main__':unittest.main()
