# SPDX-License-Identifier: Apache-2.0
"""Synthetic Gradle-format fixtures only; no actual dependency or cache access."""
import importlib
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import sys
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging/fdroid'))
M=importlib.import_module('check-reviewed-gradle-metadata')
P=M.preflight
SOURCE='a'*40
SHA='b'*64

def xml(*,config=None,component=None,root_extra=''):
    config=config if config is not None else '<verify-metadata>true</verify-metadata><verify-signatures>false</verify-signatures>'
    component=component if component is not None else f'<component group="org.example" name="module" version="1.2.3"><artifact name="module.jar"><sha256 value="{SHA}" origin="fixture only"/></artifact></component>'
    return (f'<?xml version="1.0" encoding="UTF-8"?><verification-metadata xmlns="{M.NS}"{root_extra}>'
            f'<configuration>{config}</configuration><components>{component}</components></verification-metadata>').encode()

def obs(sha=SHA,filename='module.jar',extra=()):
    return {'inputs':{'gradle':{'artifacts':[{'coordinate':'org.example/module/1.2.3','file':filename,'sha256':sha},*extra]}}}

class ReviewedGradleMetadata(unittest.TestCase):
    def test_strict_expected_metadata_hash_and_artifact_map(self):
        raw=xml()
        self.assertEqual(M.parse_metadata(raw,P.sha(raw)),{('org.example','module','1.2.3','module.jar'):SHA})
        with self.assertRaisesRegex(ValueError,'digest differs'):M.parse_metadata(raw,'c'*64)
        with self.assertRaises(ValueError):M.parse_metadata(raw+b'\n',P.sha(raw))
        with tempfile.TemporaryDirectory() as tmp:
            d=Path(tmp);p=d/'reviewed.xml';p.write_bytes(raw)
            self.assertEqual(M.read_metadata(p),raw)
            symlink=d/'symlink.xml';symlink.symlink_to(p)
            with self.assertRaises(ValueError):M.read_metadata(symlink)

    def test_broad_trust_alternate_weak_or_mutable_metadata_rejected(self):
        base=xml()
        bad=[
            xml(config='<verify-metadata>false</verify-metadata><verify-signatures>false</verify-signatures>'),
            xml(config='<verify-metadata>true</verify-metadata><verify-signatures>true</verify-signatures>'),
            xml(config='<verify-metadata>true</verify-metadata><verify-signatures>false</verify-signatures><trusted-artifacts><trust group=".*" regex="true"/></trusted-artifacts>'),
            base.replace(b'</configuration>',b'<ignored-keys/></configuration>'),
            base.replace(b'<sha256 ',b'<sha1 ').replace(b'</sha256>',b'</sha1>'),
            base.replace(b' origin="fixture only"/',b'><also-trust value="'+b'c'*64+b'"/></sha256'),
            base.replace(b'</artifact>',b'<sha256 value="'+b'c'*64+b'"/></artifact>'),
            base.replace(b'version="1.2.3"',b'version="1.2.3-SNAPSHOT"'),
            base.replace(b'version="1.2.3"',b'version="1.+"'),
            base.replace(b'name="module.jar"',b'name="../module.jar"'),
            base.replace(b'</component>',b'<artifact name="module.jar"><sha256 value="'+b'c'*64+b'"/></artifact></component>'),
            base.replace(b'<components>',b'<components><component group="org.example" name="module" version="1.2.3"><artifact name="other.jar"><sha256 value="'+b'c'*64+b'"/></artifact></component>'),
            base.replace(b'<verification-metadata ',b'<!DOCTYPE verification-metadata [<!ENTITY x "fixture">]><verification-metadata '),
            xml(root_extra=' unexpected="true"'),
        ]
        for raw in bad:
            with self.subTest(raw=raw[:70]),self.assertRaises(ValueError):M.parse_metadata(raw,P.sha(raw))

    def test_exact_coverage_requires_existing_two_input_validation_and_no_admission(self):
        raw=xml();left=obs();right=obs()
        with patch.object(P,'compare',return_value={'input_manifest_sha256':'c'*64}) as compare:
            r=M.cover(left,right,SOURCE,raw,P.sha(raw))
            compare.assert_called_once_with(left,right,SOURCE)
            self.assertTrue(r['exact_checksum_coverage_observed']);self.assertEqual(r['checked_artifact_count'],1)
            for k in ('independent_upstream_artifact_provenance_verified','actual_complete_dependency_graph_verified',
                      'actual_gradle_dependency_lock_verified','actual_gradle_strict_build_verification_verified',
                      'independent_builder_provenance_verified','offline_build_verified','developer_signature_verified','admitted','publication_authorized'):
                self.assertFalse(r[k])
            for a,b in ((obs('d'*64),right),(left,obs(filename='other.jar')),
                        (obs(extra=[{'coordinate':'org.example/module/1.2.3','file':'other.jar','sha256':'d'*64}]),right),
                        ({'inputs':{'gradle':{'artifacts':[]}}},right)):
                with self.assertRaisesRegex(ValueError,'exactly cover'):M.cover(a,b,SOURCE,raw,P.sha(raw))
        with patch.object(P,'compare',side_effect=ValueError('real preflight rejected')),patch.object(M,'parse_metadata') as parse:
            with self.assertRaisesRegex(ValueError,'real preflight rejected'):M.cover(left,right,SOURCE,raw,P.sha(raw))
            parse.assert_not_called()

if __name__=='__main__':unittest.main()
