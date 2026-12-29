# SPDX-License-Identifier: Apache-2.0
from pathlib import Path
import tempfile
import os
import unittest
from unittest.mock import patch
import sys
from zipfile import ZipFile
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging'))
import guided_android_qa_install as install

class InstallGuard(unittest.TestCase):
    def test_legacy_preview_and_explicit_play_mode(self):
        preview=install.arguments(['qa.apk','guided-evidence'])
        self.assertEqual((preview.package,preview.code,preview.play),(install.PREVIEW,992022,False))
        play=install.arguments(['qa.aab','guided-evidence','--play-splits','--aab-sha256','a'*64,'--bundletool','bundletool.jar'])
        self.assertEqual((play.package,play.code,play.play),(install.PLAY,990022,True))
        self.assertEqual(preview.activity,'org.ocfproject.ocf.preview/.MainActivity')
        self.assertEqual(play.activity,'org.ocfproject.ocf/org.ocfproject.ocf.preview.MainActivity')
        for extra in (['--play-splits'],['--aab-sha256','a'*64],['--play-splits','--aab-sha256','0'*64,'--bundletool','x']):
            with self.assertRaises(SystemExit):
                install.arguments(['qa.aab','guided-evidence',*extra])

    def test_complete_split_inventory_only(self):
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp);base=root/'base.apk';native=root/'split.apk'
            with ZipFile(base,'w') as z:z.writestr('assets/stillwater/index.html','html')
            with ZipFile(native,'w') as z:
                for lib in install.NATIVE:z.writestr('lib/x86_64/'+lib,'fixture')
            self.assertEqual(install.split_inventory(root),[base,native])
            with ZipFile(native,'a') as z:z.writestr('lib/arm64-v8a/libapp.so','wrong ABI')
            with self.assertRaisesRegex(ValueError,'ABI'):
                install.split_inventory(root)
            native.unlink()
            with self.assertRaisesRegex(ValueError,'split'):
                install.split_inventory(root)
            with ZipFile(native,'w') as z:z.writestr('lib/x86_64/libapp.so','partial')
            with self.assertRaisesRegex(ValueError,'native inventory'):
                install.split_inventory(root)

    def test_installed_exact_readback_rejects_wrong_package_version_abi_and_bytes(self):
        cert='c'*64;paths=['/data/app/~~a/org.ocfproject.ocf-a/base.apk','/data/app/~~a/org.ocfproject.ocf-a/split_config.x86_64.apk']
        expected={'a'*64,'b'*64}
        def shell(*args,**kwargs):
            if args[:2]==('dumpsys','package'):return b'  versionCode=990022 minSdk=24 targetSdk=36\n  versionName=0.1.0-alpha.990022\n  primaryCpuAbi=x86_64\n'
            if args[:2]==('pm','path'):return ('\n'.join('package:'+p for p in paths)+'\n').encode()
            if args[:3]==('cmd','package','resolve-activity'):return (install.PLAY_ACTIVITY+'\n').encode()
            if args[0]=='sha256sum':return (('a' if args[1]==paths[0] else 'b')*64+'  '+args[1]+'\n').encode()
            raise AssertionError(args)
        r=install.installed_play(shell,expected,cert)
        self.assertEqual(r['package'],install.PLAY);self.assertEqual(r['signer_sha256'],cert)
        self.assertEqual(set(r['installed_split_sha256']),expected)
        def shortened(*args,**kwargs):
            if args[:3]==('cmd','package','resolve-activity'):return b'org.ocfproject.ocf/.preview.MainActivity\n'
            return shell(*args,**kwargs)
        self.assertEqual(install.installed_play(shortened,expected,cert)['activity'],install.PLAY_ACTIVITY)
        for corrupt in ('versionCode=990023','versionName=0.1.0-alpha.1','primaryCpuAbi=arm64-v8a','package:/data/app/~~a/org.ocfproject.ocf.preview-a/base.apk','hash','partial','wrong_activity'):
            def bad(*args,**kwargs):
                raw=shell(*args,**kwargs)
                if corrupt.startswith('versionCode') and args[0]=='dumpsys':return raw.replace(b'versionCode=990022',corrupt.encode())
                if corrupt.startswith('versionName') and args[0]=='dumpsys':return raw.replace(b'versionName=0.1.0-alpha.990022',corrupt.encode())
                if corrupt.startswith('primaryCpuAbi') and args[0]=='dumpsys':return raw.replace(b'primaryCpuAbi=x86_64',corrupt.encode())
                if corrupt.startswith('package:') and args[0]=='pm':return corrupt.encode()+b'\n'
                if corrupt=='wrong_activity' and args[:3]==('cmd','package','resolve-activity'):return b'org.ocfproject.ocf/.MainActivity\n'
                if corrupt=='hash' and args[0]=='sha256sum':return raw.replace(b'a'*64,b'd'*64)
                if corrupt=='partial' and args[0]=='pm':return raw.splitlines()[0]+b'\n'
                return raw
            with self.subTest(corrupt=corrupt),self.assertRaises(ValueError):install.installed_play(bad,expected,cert)

    def test_actual_orchestration_generates_disposable_complete_set_before_install(self):
        with tempfile.TemporaryDirectory() as temp:
            runner=Path(temp);bundle=runner/'qa.aab';jar=runner/'bundletool.jar';jar.write_bytes(b'fixture')
            with ZipFile(bundle,'w') as z:z.writestr('base/assets/stillwater/index.html','fixture')
            evidence=runner/'guided-evidence';evidence.mkdir()
            a=install.arguments([str(bundle),str(evidence),'--play-splits','--aab-sha256',install.digest_file(bundle),'--bundletool',str(jar)])
            events=[];split_files=[];paths=[]
            def host(args,timeout=180):
                args=list(map(str,args));events.append(args)
                if 'version' in args:return b'1.18.3'
                if '-genkeypair' in args:Path(args[args.index('-keystore')+1]).write_bytes(b'throwaway fixture')
                if '-exportcert' in args:return b'cert fixture'
                if 'build-apks' in args:
                    Path(next(x.split('=',1)[1] for x in args if x.startswith('--output='))).write_bytes(b'generated fixture')
                if 'extract-apks' in args:
                    d=Path(next(x.split('=',1)[1] for x in args if x.startswith('--output-dir=')))
                    base=d/'base.apk';native=d/'native.apk'
                    with ZipFile(base,'w') as z:z.writestr('assets/stillwater/index.html','fixture')
                    with ZipFile(native,'w') as z:
                        for lib in install.NATIVE:z.writestr('lib/x86_64/'+lib,'fixture')
                    split_files.extend((base,native))
                if 'badging' in args:
                    if Path(args[-1]).name=='native.apk':
                        return b"package: name='org.ocfproject.ocf' versionCode='990022' versionName='' split='config.x86_64'\n"
                    return b"package: name='org.ocfproject.ocf' versionCode='990022' versionName='0.1.0-alpha.990022'\n"
                if 'manifest' in args and 'print' in args:
                    config=Path(args[-1]).name=='native.apk'
                    extra=' split="config.x86_64"' if config else ' android:versionName="0.1.0-alpha.990022"'
                    app=' android:hasCode="false"' if config else ''
                    return f'<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="org.ocfproject.ocf" android:versionCode="990022"{extra}><application{app}/></manifest>'.encode()
                return b''
            def adb(*args,**kwargs):
                self.assertEqual(args[0],'install-multiple')
                self.assertEqual(set(map(Path,args[1:])),set(split_files))
                self.assertTrue(any('check-android-delivery.py' in x for cmd in events for x in cmd))
                self.assertFalse(any(p.suffix=='.p12' for p in runner.rglob('*')))
                paths.extend('/data/app/~~a/org.ocfproject.ocf-a/'+p.name for p in split_files)
                return b'Success'
            def shell(*args,**kwargs):
                if args==('getprop','ro.build.version.sdk'):return b'35'
                if args==('getprop','ro.product.cpu.abi'):return b'x86_64'
                if args[:3]==('pm','list','packages'):return b''
                if args[:2]==('dumpsys','package'):return b'  versionCode=990022 minSdk=24 targetSdk=36\n  versionName=0.1.0-alpha.990022\n  primaryCpuAbi=x86_64\n'
                if args[:2]==('pm','path'):return ('\n'.join('package:'+p for p in paths)+'\n').encode()
                if args[:3]==('cmd','package','resolve-activity'):return (install.PLAY_ACTIVITY+'\n').encode()
                if args[0]=='sha256sum':return (install.digest_file(split_files[paths.index(args[1])])+'  '+args[1]+'\n').encode()
                raise AssertionError(args)
            with patch.dict(os.environ,{'GITHUB_ACTIONS':'true','RUNNER_TEMP':temp,'ANDROID_HOME':'/sdk','JAVA_HOME':'/java'}),patch.object(install,'BUNDLETOOL_SHA256',install.digest_file(jar)),patch.object(install,'host_command',side_effect=host):
                install.install_play(a,adb,shell,lambda:events.append(['owned']))
                self.assertTrue((evidence/'play-split-install-receipt.json').is_file())
                import json
                v=json.loads((evidence/'play-split-version-receipt.json').read_bytes())
                self.assertTrue(v['verified_before_install']);self.assertFalse(v['installed_runtime_verified'])
                self.assertEqual([r['manifest_version_name_state'] for r in v['rows']],['expected','absent'])
                self.assertFalse(any(p.suffix in ('.apk','.apks','.p12') for p in runner.rglob('*')))
                events.clear()
                a.aab_sha256='f'*64
                with self.assertRaisesRegex(ValueError,'AAB digest mismatch'):install.install_play(a,adb,shell,lambda:events.append(['owned']))
                self.assertEqual(events,[['owned']])

    def test_actual_bundletool_config_version_semantics_and_rejections(self):
        a='http://schemas.android.com/apk/res/android'
        def xml(*,split=None,name=None,package=install.PLAY,code='990022',has_code='false'):
            extras=(' split="'+split+'"' if split is not None else '')+(' android:versionName="'+name+'"' if name is not None else '')
            return f'<manifest xmlns:android="{a}" package="{package}" android:versionCode="{code}"{extras}><application android:hasCode="{has_code}"/></manifest>'.encode()
        def bad(*,split=None,name=None,package=install.PLAY,code='990022'):
            extras=(" versionName='"+name+"'" if name is not None else '')+(" split='"+split+"'" if split is not None else '')
            return f"package: name='{package}' versionCode='{code}'{extras}\n".encode()
        v=install.VERSION;config='config.x86_64'
        obs={}
        self.assertEqual(install.validate_split_version(bad(name=v),xml(name=v),is_base=True,observation=obs),'base')
        self.assertEqual(install.validate_split_version(bad(split=config,name=''),xml(split=config),is_base=False,observation=obs),config)
        self.assertEqual(obs['manifest_version_name_state'],'absent')
        self.assertEqual(install.validate_split_version(bad(split=config),xml(split=config),is_base=False,observation={}),config)
        self.assertEqual(install.validate_split_version(bad(split=config,name=v),xml(split=config,name=v),is_base=False,observation={}),config)
        for is_base,b,m in (
            (True,bad(name=''),xml()),
            (True,bad(name=v),xml()),
            (True,bad(split=config,name=v),xml(split=config,name=v)),
            (False,bad(split=config,name='other'),xml(split=config)),
            (False,bad(split=config,name=''),xml(split=config,name='')),
            (False,bad(split=config,name=''),xml(split=config,name=v)),
            (False,bad(split=config,name=v),xml(split=config)),
            (False,bad(split=config,name=v),xml(split=config,name='wrong')),
            (False,bad(split='feature',name=''),xml(split='feature')),
            (False,bad(split=config,name=''),xml(split='config.arm64_v8a')),
            (False,bad(split=config,code='1',name=''),xml(split=config)),
            (False,bad(split=config,name=''),xml(split=config,code='1')),
            (False,bad(split=config,package=install.PREVIEW,name=''),xml(split=config)),
            (False,bad(split=config,name=''),xml(split=config,package=install.PREVIEW)),
            (False,bad(split=config,name=''),xml(split=config,has_code='true')),
            (False,bad(split=config,name='')+bad(split=config,name=''),xml(split=config)),
        ):
            with self.subTest(b=b,m=m),self.assertRaises(ValueError):
                install.validate_split_version(b,m,is_base=is_base,observation={})
        with tempfile.TemporaryDirectory() as temp:
            d=Path(temp);base=d/'base.apk';cfg=d/'config.apk';base.write_bytes(b'base');cfg.write_bytes(b'cfg')
            with patch.object(install,'host_command',side_effect=[bad(name=v),xml(name=v),bad(split=config,name='unexpected'),xml(split=config)]):
                with self.assertRaisesRegex(ValueError,'Config split version name mismatch'):
                    install.verify_selected_split_versions([base,cfg],base,d,d/'analyzer',d,'a'*64,'b'*64)
            import json
            witness=json.loads((d/'play-split-version-receipt.json').read_bytes())
            self.assertFalse(witness['verified_before_install'])
            self.assertTrue(witness['rows'][0]['verified']);self.assertFalse(witness['rows'][1]['verified'])
            self.assertEqual(witness['rows'][1]['badging_version_name_state'],'other')
            self.assertNotIn('unexpected',json.dumps(witness))

    def test_preview_receipt_literal_and_play_scope_remain_distinct(self):
        source=(ROOT/'packaging/guided-android-runtime-qa.py').read_text()
        for expression in ("'play-runtime-receipt.txt' if QA.play else 'runtime-receipt.txt'",
                           "'Actual installed disposable API35 x64 Android.'",
                           "'Actual installed disposable API35 x64 Android Play-shaped synthetic split set.'",
                           "shell('am','start','-W','-n',QA.activity"):
            self.assertIn(expression,source)
        self.assertNotIn("PACKAGE+'/.MainActivity'",source)
