# SPDX-License-Identifier: Apache-2.0
import copy
import hashlib
import importlib
import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
V=importlib.import_module('verify-armv7-public-readback')
TAG='v0.1.0-alpha.999';SOURCE='a'*40
APK='ocf-preview_0.1.0-alpha.999_android_armv7.apk'


class PublicReadbackTest(unittest.TestCase):
    def test_exact_separate_readback_and_legacy_immutability(self):
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp); prepared=root/'prepared'; downloaded=root/'downloaded';prepared.mkdir();downloaded.mkdir()
            fixture=b'unsigned synthetic fixture bytes, not an installer'
            digest=lambda x:hashlib.sha256(x).hexdigest()
            receipt={'schema':1,'tag':TAG,'assets':[{'file':APK,'package':'org.ocfproject.ocf.preview','abi':'armeabi-v7a','build':2999,'minimumSdk':24,'signerSha256':V.SIGNER,'bytes':len(fixture),'sha256':digest(fixture)}]}
            files={APK:fixture,APK+'.sha256':f'{digest(fixture)}  {APK}\n'.encode(),V.RECEIPT:json.dumps(receipt).encode()}
            def asset(i,name,raw):
                return dict(id=i,name=name,digest='sha256:'+digest(raw),size=len(raw),state='uploaded',browser_download_url=f'{V.REPOSITORY}/download/{TAG}/{name}')
            pair=b'exact fixture legacy pair'
            before=dict(id=1,tag_name=TAG,draft=False,prerelease=True,body='frozen',html_url=f'{V.REPOSITORY}/tag/{TAG}',assets=[asset(2,V.PAIR,pair),asset(3,'OCF-ANDROID-UPDATE.json',pair)])
            after=copy.deepcopy(before)
            for i,(name,raw) in enumerate(files.items(),4):
                (prepared/name).write_bytes(raw);(downloaded/name).write_bytes(raw);after['assets'].append(asset(i,name,raw))
            prep=dict(schema=1,tag=TAG,source=SOURCE,run_attempt=1,release_id=1,publication_authorized=False,unsigned={'armv7':{}},signed=receipt)
            ref=dict(ref='refs/tags/'+TAG,object=dict(type='commit',sha=SOURCE))
            args=[TAG,SOURCE,prep,prepared,downloaded,after,before,ref,V.abi.TRIPLE_PROFILE]
            self.assertTrue(V.verify(*args)['legacy_assets_unchanged'])
            modified=copy.deepcopy(after);modified['assets'][0]['digest']='sha256:'+'f'*64
            bad=args.copy();bad[5]=modified
            with self.assertRaisesRegex(ValueError,'Existing published asset changed'):V.verify(*bad)
            bad=args.copy();bad[-1]=V.abi.LEGACY_PROFILE
            with self.assertRaisesRegex(ValueError,'qualified product source'):V.verify(*bad)
            (downloaded/APK).write_bytes(b'changed')
            with self.assertRaisesRegex(ValueError,'Downloaded public bytes differ'):V.verify(*args)

if __name__=='__main__': unittest.main()
