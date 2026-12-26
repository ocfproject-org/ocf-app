import hashlib
import importlib.util
from pathlib import Path
import struct
import tempfile
import unittest
import zlib

APPLE=Path(__file__).resolve().parents[1]
sp=importlib.util.spec_from_file_location('listing_capture',APPLE/'store-listing-screenshot.py')
listing=importlib.util.module_from_spec(sp); sp.loader.exec_module(listing)


def png(w,h,color=2,truncate=False):
    def chunk(t,p): return struct.pack('>I',len(p))+t+p+struct.pack('>I',zlib.crc32(t+p)&0xffffffff)
    n=3 if color==2 else 4
    rows=(b'\0'+b'\0'*(w*n))*h
    if truncate: rows=rows[:-1]
    return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,color,0,0,0))+chunk(b'IDAT',zlib.compress(rows))+chunk(b'IEND',b'')


def candidate():
    # Deliberately synthetic: fixtures do not assert an actual Apple signed build.
    return {'schema':1,'source':'a'*40,'build':286,'release_version':'0.1.0-alpha.286','marketing_version':'0.1.0',
            'bundle_id':listing.BUNDLE,'team_id':'B4N594FPL6','platform':'ios','audience':'APP_STORE_ELIGIBLE','processing_state':'VALID',
            'signed_package_sha256':'b'*64,'locale_receipt_sha256':'c'*64,'signed_acceptance_receipt_sha256':'d'*64,
            'ui_parity_receipt_sha256':'e'*64,'published_release_id':123,'actual_signed_acceptance_reviewed':True,
            'simulator_or_mac_parity_reviewed':True}


class ListingEvidenceTests(unittest.TestCase):
    def test_requires_reviewed_standard_candidate_and_separate_build(self):
        good=candidate(); listing.candidate(good,'iphone-large'); listing.candidate(good,'ipad-13')
        for field,bad in [('build',285),('bundle_id','org.ocfproject.ocfPreview'),('team_id','SYNTH12345'),('audience','INTERNAL_ONLY'),
                          ('processing_state','PROCESSING'),('actual_signed_acceptance_reviewed',False),
                          ('simulator_or_mac_parity_reviewed',False),('signed_acceptance_receipt_sha256',None),
                          ('release_version','0.1.0-alpha.285'),('platform','macos')]:
            with self.subTest(field=field),self.assertRaises(ValueError): listing.candidate(dict(good,**{field:bad}),'iphone-large')
        with self.assertRaises(ValueError): listing.candidate(dict(good,platform='macos'),'mac')
        listing.candidate(dict(good,platform='macos',mac_category_uti='public.app-category.lifestyle'),'mac')

    def test_native_required_sizes_transparency_and_integrity(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'capture.png'; p.write_bytes(png(1320,2868)); self.assertEqual(listing.image_shape(p,'iphone-large'),(1320,2868))
            for w,h,color,truncate in [(1206,2622,2,False),(1320,2868,6,False),(1320,2868,2,True)]:
                p.write_bytes(png(w,h,color,truncate));
                with self.assertRaises(ValueError): listing.image_shape(p,'iphone-large')
            p.write_bytes(png(2752,2064)); self.assertEqual(listing.image_shape(p,'ipad-13'),(2752,2064))
            p.write_bytes(png(1440,900)); self.assertEqual(listing.image_shape(p,'mac'),(1440,900))
            with self.assertRaises(ValueError): listing.image_shape(p,'iphone-large')

    def test_receipt_is_review_only_and_hash_bound(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'capture.png'; raw=png(1284,2778); p.write_bytes(raw)
            receipt=listing.record(p,candidate(),'iphone-large','fr','timeline','synthetic fixture only')
            self.assertIs(receipt['review_only'],True);self.assertIs(receipt['human_visual_review_pending'],True)
            self.assertEqual(receipt['sha256'],hashlib.sha256(raw).hexdigest())
            with self.assertRaises(ValueError): listing.record(p,candidate(),'iphone-large','es','projectm','synthetic')

    def test_exact_legacy_metadata_copy_and_limits(self):
        import json
        data=json.loads((APPLE.parents[1]/'docs/store-listings/apple-public-alpha287-review.json').read_text())
        self.assertTrue(data['review_only']); self.assertFalse(data['store_upload_authorized']); self.assertFalse(data['public_build_selected'])
        self.assertEqual(set(data['localizations']),set(listing.LOCALES))
        for locale,fields in data['localizations'].items():
            self.assertLessEqual(len(fields['name']),30); self.assertLessEqual(len(fields['subtitle']),30)
            self.assertLessEqual(len(fields['promotional_text']),170); self.assertLessEqual(len(fields['description']),4000)
            self.assertLessEqual(len(fields['keywords'].encode()),100)
            self.assertIsNone(fields['whats_new']); self.assertNotIn('ProjectM',fields['description'])
            self.assertEqual(hashlib.sha256(json.dumps(fields,ensure_ascii=False,sort_keys=True,separators=(',',':')).encode()).hexdigest(),data['copy_origin']['apple_fields_sha256'][locale])


if __name__=='__main__':unittest.main()
