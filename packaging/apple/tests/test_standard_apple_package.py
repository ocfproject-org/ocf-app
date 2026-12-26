"""Synthetic local tests only: never import a real certificate or sign a package."""
import datetime as dt
import hashlib
import importlib.util
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile
import unittest

APPLE=Path(__file__).resolve().parents[1]
REPO=APPLE.parents[1]
sys.path.insert(0,str(APPLE))
sp=importlib.util.spec_from_file_location('standard',APPLE/'verify-standard-apple-package.py'); standard=importlib.util.module_from_spec(sp);sp.loader.exec_module(standard)
sp=importlib.util.spec_from_file_location('mac_store',APPLE/'mac-app-store-release.py');mac=importlib.util.module_from_spec(sp);sp.loader.exec_module(mac)


class StandardAppleTests(unittest.TestCase):
    def test_privacy_manifest_semantic_equality_and_tamper(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp); actual=root/'packaged.xcprivacy'
            for platform in ('ios','macos'):
                reviewed=REPO/platform/'Runner/PrivacyInfo.xcprivacy'; data=plistlib.loads(reviewed.read_bytes());actual.write_bytes(plistlib.dumps(data,fmt=plistlib.FMT_BINARY));standard.privacy(reviewed,actual)
                actual.write_bytes(plistlib.dumps(dict(data,NSPrivacyTracking=True)))
                with self.assertRaises(ValueError): standard.privacy(reviewed,actual)
                actual.unlink()
                with self.assertRaises(ValueError): standard.privacy(reviewed,actual)

    def test_standard_rejects_internal_marker_and_mac_category_missing(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp); source=root/'source.plist'; packed=root/'packed.plist'
            source.write_bytes(plistlib.dumps({}));standard.standard_info(source)
            for bad in (True,'true','false',1):
                source.write_bytes(plistlib.dumps({'TFInternalTestingOnly':bad}))
                with self.assertRaises(ValueError): standard.standard_info(source)
            with self.assertRaises(ValueError): standard.category(REPO/'macos/Runner/Info.plist')
            for category in standard.CATEGORIES:
                source.write_bytes(plistlib.dumps({'LSApplicationCategoryType':category}));packed.write_bytes(source.read_bytes());standard.category(source,packed)
                packed.write_bytes(plistlib.dumps({'LSApplicationCategoryType':'public.app-category.music'}))
                with self.assertRaises(ValueError): standard.category(source,packed)

    def test_actual_synthetic_der_leaf_and_installer_fingerprint_binding(self):
        # Generate two ephemeral self-signed *synthetic* certificates; mock
        # platform signature text only to test parsing/fingerprint binding.
        # This is not Apple CA trust, codesign, provisioning, or productbuild.
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            def der(name):
                key=root/(name+'.key');cert=root/(name+'.pem')
                subprocess.run(['openssl','req','-x509','-newkey','rsa:2048','-nodes','-subj','/CN=OCF synthetic '+name,
                                '-days','1','-keyout',str(key),'-out',str(cert)],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,check=True)
                return subprocess.check_output(['openssl','x509','-in',str(cert),'-outform','DER'])
            leaf,installer=der('app'),der('installer');team='ZZZZZZZZZZ';bundle='org.ocfproject.ocf';uid='0e020fd9-390b-42a0-bdcb-3ae65fb78ef0';now=dt.datetime(2026,1,1)
            profile={'UUID':uid,'Platform':['OSX'],'ApplicationIdentifierPrefix':[team],'TeamIdentifier':[team],
                     'CreationDate':now-dt.timedelta(days=1),'ExpirationDate':now+dt.timedelta(days=1),
                     'Entitlements':{'com.apple.application-identifier':team+'.'+bundle,'com.apple.developer.team-identifier':team},'DeveloperCertificates':[leaf]}
            for n in ('expected-profile.plist','embedded-profile.plist'):(root/n).write_bytes(plistlib.dumps(profile))
            (root/'signing-leaf0').write_bytes(leaf)
            (root/'info.plist').write_bytes(plistlib.dumps({'CFBundleIdentifier':bundle,'CFBundlePackageType':'APPL','CFBundleShortVersionString':'0.1.0','CFBundleVersion':'286','CFBundleSupportedPlatforms':['MacOSX'],'CFBundleExecutable':'OCF','LSMinimumSystemVersion':'12.0','DTSDKName':'macosx26.5'}))
            e={'com.apple.security.app-sandbox':True};(root/'source.plist').write_bytes(plistlib.dumps(e));(root/'entitlements.plist').write_bytes(plistlib.dumps({**e,'com.apple.application-identifier':team+'.'+bundle,'com.apple.developer.team-identifier':team}));(root/'signature.log').write_text(f'TeamIdentifier={team}\nAuthority=Apple Distribution: Synthetic ({team})\n')
            mac.inspect(root,root/'source.plist',(bundle,team,'0.1.0','286'),now)
            (root/'signing-leaf0').write_bytes(installer)
            with self.assertRaises(ValueError): mac.inspect(root,root/'source.plist',(bundle,team,'0.1.0','286'),now)
            pkg_name=f'3rd Party Mac Developer Installer: Synthetic ({team})'; fingerprint=hashlib.sha256(installer).hexdigest()
            raw=f'Status: signed by a certificate trusted by macOS\n 1. {pkg_name}\n SHA256 Fingerprint: {fingerprint}\n'
            mac.package_signature(raw,pkg_name,fingerprint)
            with self.assertRaises(ValueError): mac.package_signature(raw,pkg_name,hashlib.sha256(leaf).hexdigest())

    def test_all_public_stages_pinned_and_holds_retained(self):
        for name in ('apple-testflight','apple-mac-app-store','apple-notarization'):
            w=(REPO/'.github/workflows'/f'{name}.yml').read_text()
            self.assertIn('referencing==0.37.0',w); self.assertLess(w.index('pip install'),w.index('stage-production.sh'))
            self.assertLess(w.index('production-readiness.py'),w.index('candidate:'))
        self.assertIn('mac-app-store-readiness.py',(REPO/'.github/workflows/apple-mac-app-store.yml').read_text())
        for n in ('signing.sh','mac-app-store-signing.sh','macos-signing.sh'):
            s=(APPLE/n).read_text();self.assertIn('verify-standard-apple-package.py privacy',s);self.assertIn('verify-standard-apple-package.py standard-info',s)
        self.assertNotIn('verify-standard-apple-package.py',(APPLE/'internal-qa-signing.sh').read_text())


if __name__=='__main__':unittest.main()
