import importlib.util
import json
from pathlib import Path
import struct
import tempfile
import unittest

spec=importlib.util.spec_from_file_location('capture',Path(__file__).with_name('capture.py'))
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)

def fixture_witness(locale,screen):
    choice,tag=m.LANGUAGE_CHOICES[locale]
    return {'expected_choice':choice,'initial_persisted_choice':choice,'initial_selected_choice':choice,
            'initial_locale':tag,'initial_language_error':False,'initial_language_read_failed':False,
            'persisted_choice':choice,'selected_choice':choice,'observed_locale':tag,'route_locale':tag,
            'language_error':False,'language_read_failed':False,'language_warning_visible':False,
            'modal_visible':False,'settings_selection':choice if screen=='08-settings' else None}

class CaptureTests(unittest.TestCase):
    def test_explicit_language_marker_all_routes_and_locales(self):
        for name in m.expected():
            locale=next(l for l in m.LOCALES if name[4:].startswith(l+'-'));screen=name[5+len(locale):]
            witness=fixture_witness(locale,screen)
            self.assertEqual(m.check_ready_marker(name,json.dumps({'schema':2,'name':name,'language_witness':witness})),witness)

    def test_english_same_locale_fallback_cannot_admit_capture(self):
        name='001-en-US-01-play';witness=fixture_witness('en-US','01-play')
        for key in ('initial_persisted_choice','initial_selected_choice','persisted_choice','selected_choice'):
            with self.subTest(key=key):
                altered=dict(witness,**{key:'device'})
                with self.assertRaisesRegex(ValueError,'fallback rejected'):m.check_language_witness(name,altered)
        for key in ('initial_language_error','initial_language_read_failed','language_error','language_read_failed','language_warning_visible','modal_visible'):
            with self.subTest(key=key):
                with self.assertRaisesRegex(ValueError,'warning/error or modal'):m.check_language_witness(name,dict(witness,**{key:True}))
        with self.assertRaisesRegex(ValueError,'Initial or current'):m.check_language_witness(name,dict(witness,initial_locale='es'))
        with self.assertRaisesRegex(ValueError,'missing exact explicit language witness'):m.check_ready_marker(name,name+'\n')
        with self.assertRaisesRegex(ValueError,'Missing exact explicit'):m.check_language_witness(name,None)

    def test_settings_selection_is_required_and_must_match(self):
        name='008-en-US-08-settings';witness=fixture_witness('en-US','08-settings')
        for selection in (None,'device','spanish'):
            with self.assertRaisesRegex(ValueError,'Settings language selection'):m.check_language_witness(name,dict(witness,settings_selection=selection))
        self.assertEqual(m.check_language_witness(name,witness),witness)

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
