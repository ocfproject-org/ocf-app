# SPDX-License-Identifier: Apache-2.0
"""Portable synthetic cache fixtures; never read the machine's actual cache."""
import hashlib,importlib,json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import sys
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging/fdroid'))
P=importlib.import_module('preflight-offline-inputs')
G=P.gate
SOURCE='a'*40
VERSION='0.1.0-alpha.355'
BUILD=355
LOCK=(ROOT/'pubspec.lock').read_bytes()

class OfflineInputPreflight(unittest.TestCase):
    def test_exact_lock_shape_and_unsupported_source(self):
        hosted,sdk=P.parse_pub_lock(LOCK)
        self.assertEqual(len(hosted),44);self.assertEqual(len(sdk),5)
        self.assertIn('flutter',sdk);self.assertEqual(hosted['async']['version'],'2.13.1')
        for bad in (LOCK.replace(b'https://pub.dev',b'https://foreign.example',1),
                    LOCK.replace(b'source: hosted',b'source: git',1),
                    LOCK.replace(b'      sha256:',b'      unknown:',1),
                    LOCK.replace(b'  async:',b'  flutter:',1)):
            with self.assertRaises(ValueError):P.parse_pub_lock(bad)

    def test_pub_only_locked_packages_and_exact_hash_sidecar(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);hosted,sdk=P.parse_pub_lock(LOCK)
            for name,row in hosted.items():
                key=name+'-'+row['version'];package=root/'hosted/pub.dev'/key;package.mkdir(parents=True)
                (package/'source.dart').write_text('synthetic '+name)
                sidecar=root/'hosted-hashes/pub.dev'/(key+'.sha256');sidecar.parent.mkdir(parents=True,exist_ok=True)
                sidecar.write_text(row['archive_sha256']+'\n')
            first=P.observe_pub(root,LOCK)
            self.assertEqual(first['locked_package_count'],44)
            self.assertFalse(first['archive_content_provenance_verified'])
            (root/'hosted/pub.dev/async-2.13.1/source.dart').write_text('changed')
            second=P.observe_pub(root,LOCK)
            self.assertNotEqual(first['package_trees']['async'],second['package_trees']['async'])
            (root/'hosted-hashes/pub.dev/async-2.13.1.sha256').write_text('0'*64)
            with self.assertRaisesRegex(ValueError,'hash sidecar'):P.observe_pub(root,LOCK)
            (root/'credentials.json').write_text('fixture not read')
            with self.assertRaisesRegex(ValueError,'credential config'):P.observe_pub(root,LOCK)

    def test_gradle_public_artifact_shape_sha_and_no_config(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);modules=root/'caches/modules-2';(modules/'metadata-2.107').mkdir(parents=True)
            payload=b'synthetic jar';h=hashlib.sha1(payload).hexdigest()
            p=modules/'files-2.1/org.example/module/1.2.3'/h/'module.jar';p.parent.mkdir(parents=True);p.write_bytes(payload)
            first=P.observe_gradle(root);self.assertEqual(first['artifact_count'],1)
            self.assertEqual(first['artifacts'][0]['sha256'],hashlib.sha256(payload).hexdigest())
            self.assertFalse(first['dependency_resolution_verified']);self.assertFalse(first['metadata_complete_verified'])
            p.write_bytes(b'tampered')
            with self.assertRaisesRegex(ValueError,'SHA1 path'):P.observe_gradle(root)
            p.write_bytes(payload)
            (root/'gradle.properties').write_text('fixture not read')
            with self.assertRaisesRegex(ValueError,'private or init'):P.observe_gradle(root)
            (root/'gradle.properties').unlink()
            (p.parent/'other.jar').symlink_to(p)
            with self.assertRaisesRegex(ValueError,'Redirected'):P.observe_gradle(root)

    def test_equal_manifests_never_claim_independence_or_admission(self):
        hosted,sdk=P.parse_pub_lock(LOCK)
        pub={'locked_package_count':len(hosted),'sdk_packages':sdk,'package_trees':{
             k:{**v,'files':1,'bytes':1,'tree_sha256':'a'*64} for k,v in hosted.items()},
             'bytes':len(hosted),'archive_sidecars_verified':True,'archive_content_provenance_verified':False}
        artifacts=[{'coordinate':'org.example/module/1.2.3','file':'fixture.jar','bytes':1,'sha256':'b'*64,'sha1':'c'*40,'executable_bits':0}]
        gradle={'artifact_count':1,'bytes':1,'artifact_manifest_sha256':P.sha(P.canonical(artifacts)),'artifacts':artifacts,
                'metadata_directory_names':['metadata-2.107'],'metadata_complete_verified':False,'dependency_resolution_verified':False,'public_artifact_provenance_verified':False}
        wrapper=(ROOT/'android/gradle/wrapper/gradle-wrapper.properties').read_text()
        dist=next(x.split('=',1)[1] for x in wrapper.splitlines() if x.startswith('distributionSha256Sum='))
        tools={'flutter_source':P.FLUTTER,'projectm_source':P.PROJECTM,'projectm_eval_source':P.EVAL,'gradle_distribution_sha256':dist,
               'gradle_executable_sha256':'d'*64,'jdk_release_sha256':'d'*64,'jdk_java_sha256':'d'*64,
               'sdk_properties':{k:'d'*64 for k in ('platform36','build_tools','ndk','cmake')},
               'selected_tool_sha256':{k:'d'*64 for k in P.TOOL_MEMBERS},'full_toolchain_artifact_provenance_verified':False}
        locale=G.locale.receipt(G.locale.load_pins(),'fdroid',SOURCE,VERSION,BUILD)
        inputs={'canonical_root':str(P.CANONICAL_ROOT),'canonical_paths':P.PATHS,'source_date_epoch':'123','source':SOURCE,
                'version_name':VERSION,'version_code':BUILD,'source_inputs':{p:P.sha((ROOT/p).read_bytes()) for p in P.SOURCE_PATHS},
                'frozen_notes_sha256':'e'*64,'localized_note_sha256':{p:'e'*64 for p in G.notes.sync.PACK_PATHS.values()},
                'locale_receipt_sha256':P.sha(G.locale.encode(locale)),'pub':pub,'gradle':gradle,'tools':tools}
        def row(label,i):
            return {'schema':1,'scope':P.SCOPE,'builder_label':label,'inputs':i,'input_manifest_sha256':P.sha(P.canonical(i)),**P.held_flags()}
        with patch.object(P.subprocess,'check_output',return_value='123\n'):
            r=P.compare(row('a',inputs),row('b',inputs),SOURCE)
            self.assertTrue(r['observed_input_manifests_equal'])
            self.assertTrue(all(r[k] is False for k in P.held_flags()))
            different=json.loads(json.dumps(inputs));different['pub']['package_trees']['async']['tree_sha256']='f'*64
            with self.assertRaisesRegex(ValueError,'manifests differ'):P.compare(row('a',inputs),row('b',different),SOURCE)
            incomplete={'source':SOURCE}
            with self.assertRaises(ValueError):P.compare(row('a',incomplete),row('b',incomplete),SOURCE)
            fake=row('b',inputs);fake['independent_builder_provenance_verified']=True
            with self.assertRaises(ValueError):P.compare(row('a',inputs),fake,SOURCE)

if __name__=='__main__':unittest.main()
