# SPDX-License-Identifier: Apache-2.0
"""Structural regression for the SwiftPM duplicate-root-resources failure.
Actual native compile and installed channel remain independent host CI.
"""
import hashlib,json,re,shlex,subprocess,sys,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
PACKAGE=ROOT/'native/audio_sources'
class AppleSourcesScope(unittest.TestCase):
    def test_local_package_root_is_confined_and_actual_runner_targets_reference_it(self):
        self.assertFalse((ROOT/'Package.swift').exists())
        manifest=(PACKAGE/'Package.swift').read_text()
        self.assertIn('.binaryTarget(name:"OCFAppleSourceTransport",path:"staged-mega-sdk/OCFAppleSourceTransport.xcframework")',manifest)
        self.assertIn('path:"apple/Linkage"',manifest)
        self.assertIn('path:"apple"',manifest)
        self.assertIn('path:"apple/Tests"',manifest)
        cmake=(ROOT/'packaging/apple/apple-sources-proof/CMakeLists.txt').read_text()
        self.assertIn('MEGA_USE_WSUPLOAD BUILD_SHARED_LIBS',cmake)
        self.assertIn('add_subdirectory("${SDK_ROOT}" sdk)',cmake)
        self.assertIn('MEGA::SDKlib',cmake)
        script=(ROOT/'packaging/audio-sources/prepare-mega-apple-package.sh').read_text()
        self.assertIn('sdk_sha=c9b4bb1648595a27a566f0854694332bca58dd78',script)
        self.assertIn('vcpkg_sha=9e593bb18ea69cc5095e012465dcd675a822ed0d',script)
        self.assertIn('xcrun vtool -show-build',script)
        self.assertIn('xcrun libtool -static',script)
        self.assertIn('public_static_icu',script)
        self.assertIn('xcodebuild -create-xcframework',script)
        for platform,entry in (('ios','AppDelegate.swift'),('macos','MainFlutterWindow.swift')):
            p=(ROOT/platform/'Runner.xcodeproj/project.pbxproj').read_text()
            self.assertIn('relativePath = ../native/audio_sources;',p)
            self.assertIn('path = ../native/audio_sources/apple/SourceChannels.swift;',p)
            self.assertIn('productName = OCFAppleSourceTransport;',p)
            self.assertIn('productName = OCFAppleSourceStorage;',p)
            self.assertIn('AppleSourceChannels.attach(messenger:',(ROOT/platform/'Runner'/entry).read_text())
        self.assertFalse(any(p.suffix in ('.storyboard','.xib','.xcassets') or p.name.endswith('.lproj') for p in PACKAGE.rglob('*') if "staged-mega-sdk" not in p.parts))
    def test_exact_notices_present_with_no_audio_or_private_files(self):
        root=PACKAGE/'apple/Notices';receipt=json.loads((root/'receipt.json').read_bytes())
        self.assertEqual(set(p.name for p in root.iterdir()),set(receipt['files'])|{'receipt.json'})
        for name,data in receipt['files'].items():self.assertEqual(hashlib.sha256((root/name).read_bytes()).hexdigest(),data['sha256'])
        self.assertEqual(receipt['sdk_revision'],'c9b4bb1648595a27a566f0854694332bca58dd78')
    def test_link_input_collector_only_aggregates_owned_public_sdk_static_archives(self):
        collector=ROOT/'packaging/apple/apple-sources-proof/collect-link-inputs.py'
        with tempfile.TemporaryDirectory() as d:
            owned=Path(d);build=owned/'build';build.mkdir();libs=owned/'installed';libs.mkdir()
            transport=build/'libocf_apple_source_transport.a';sdk=build/'libSDKlib.a'
            for p in [transport,sdk,*[libs/n for n in ('libicui18n.a','libicuuc.a','libicudata.a')]]:p.write_bytes(b'fixture')
            link=build/'link.txt';archive=owned/'list.txt';flags=owned/'flags.txt'
            line=['clang++','probe.o',str(transport),str(sdk),'-L'+str(libs),'-licui18n','-licuuc','-licudata','-framework','Foundation','-lz','-ldl']
            link.write_text(shlex.join(line))
            cmd=[sys.executable,'-I',str(collector),str(link),str(build),str(owned),str(archive),str(flags)]
            subprocess.run(cmd,check=True)
            self.assertEqual(set(Path(p).name for p in archive.read_text().splitlines()),{'libocf_apple_source_transport.a','libSDKlib.a','libicui18n.a','libicuuc.a','libicudata.a'})
            self.assertIn('-framework Foundation',flags.read_text())
            # The actual macOS probe linked Darwin's libdl alias into libSystem.
            # Preserve it through collection, receipt validation and SwiftPM.
            self.assertIn('-ldl',shlex.split(flags.read_text()))
            self.assertIn("'sqlite3','dl'}",(ROOT/'packaging/audio-sources/prepare-mega-apple-package.sh').read_text())
            self.assertIn('.linkedLibrary("dl")',(PACKAGE/'Package.swift').read_text())
            link.write_text(shlex.join(line+['-lnotowned']))
            self.assertNotEqual(subprocess.run(cmd,stdout=subprocess.PIPE,stderr=subprocess.PIPE).returncode,0)
            link.write_text(shlex.join(line+['/usr/local/lib/libnotowned.a']))
            self.assertNotEqual(subprocess.run(cmd,stdout=subprocess.PIPE,stderr=subprocess.PIPE).returncode,0)

    def test_host_only_sdk_simulator_build_targets_concrete_device(self):
        reminder=(ROOT/'.github/workflows/apple-reminder-rehearsal.yml').read_text()
        preview=(ROOT/'.github/workflows/apple-unsigned-preview.yml').read_text()
        parity=(ROOT/'packaging/apple/native-parity-rehearsal.sh').read_text()
        for source,count in ((reminder,1),(preview,2),(parity,1)):
            lines=[line for line in source.splitlines() if 'flutter build ios --debug --simulator' in line]
            self.assertEqual(len(lines),count)
            self.assertTrue(all('FLUTTER_DEVICE_ID="$udid"' in line for line in lines))
            self.assertIn('python3 packaging/select-apple-simulator.py',source)
        self.assertIn('xcrun lipo -archs "$app/Runner"',reminder)
        self.assertIn('OBJC_CLASS_$_OCFSourceTransport',reminder)
        self.assertIn('flutter build ios --release --no-codesign',preview)
        self.assertIn('flutter build ios --release --no-codesign',parity)

    def test_host_route_is_credential_free_and_normal_stacked_path(self):
        workflow=(ROOT/'.github/workflows/apple-sources-native-qualification.yml').read_text()
        self.assertIn('branches: [main, supervisor/audio-sources-arm64-public-20270101]',workflow)
        self.assertIn('max-parallel: 1',workflow)
        self.assertNotIn('workflow_dispatch',workflow)
        self.assertNotIn('secrets.',workflow)
        self.assertIn('OCF_APPLE_AUDIO_SOURCES=true',workflow)
        fixture=(ROOT/'packaging/apple/apple-sources-host-proof.dart.template').read_text()
        self.assertIn('NativeEngine.extractClipInBackground',fixture)
        self.assertIn('expect(await savedDecoded.readAsBytes(),await sourceDecoded.readAsBytes())',fixture)
        self.assertNotIn('https://mega.nz/',fixture)
if __name__=='__main__':unittest.main()
