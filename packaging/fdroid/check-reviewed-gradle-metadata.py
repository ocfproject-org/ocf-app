#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Held exact reviewed Gradle checksum coverage of two observed cache inputs.

No Gradle invocation, dependency resolution, artifact download, lock or hash
generation, production verification metadata activation, signer or admission.
"""
import argparse
import importlib
import json
import os
from pathlib import Path
import re
import subprocess
import xml.etree.ElementTree as ET

preflight=importlib.import_module('preflight-offline-inputs')
gate=preflight.gate
synthetic=preflight.synthetic
NS='https://schema.gradle.org/dependency-verification'
Q='{'+NS+'}'
XSI='{http://www.w3.org/2001/XMLSchema-instance}'
MAX_XML=4<<20
SCOPE='held-fdroid-reviewed-gradle-checksum-coverage-only'


def require(ok,message):
    if not ok:raise ValueError(message)


def clean_text(node):
    require(not (node.text or '').strip() and not (node.tail or '').strip(),'Unexpected metadata element text')


def exact_coord(values):
    require(all(preflight.COORD.fullmatch(v) and v not in ('.','..') for v in values),
            'Unexpected Maven artifact coordinate')
    require(not re.search(r'(?i)snapshot|latest',values[2]) and not values[2].endswith('+'),
            'Mutable Maven dependency version')
    return tuple(values)


def parse_metadata(raw,expected_sha):
    require(0<len(raw)<=MAX_XML and preflight.HEX64.fullmatch(expected_sha) and expected_sha!='0'*64
            and preflight.sha(raw)==expected_sha,'Actual reviewed verification metadata digest differs')
    # Never consult a remote DTD/schema/entity or permit alternate encoding
    # tricks around the DTD/entity guard. The Gradle file is reviewed UTF-8.
    text=raw.decode('utf-8')
    require(not re.search(r'<!\s*(?:DOCTYPE|ENTITY)\b',text,re.I),'DTD/entity metadata is not admitted')
    try:root=ET.fromstring(text)
    except ET.ParseError:raise ValueError('Malformed Gradle verification metadata') from None
    require(root.tag==Q+'verification-metadata','Expected Gradle verification metadata namespace')
    require(set(root.attrib)<= {XSI+'schemaLocation'},'Unexpected root metadata attributes')
    schema=root.get(XSI+'schemaLocation')
    if schema is not None:
        require(re.fullmatch(re.escape(NS)+r'\s+'+re.escape(NS)+r'/dependency-verification-1\.[0-4]\.xsd',schema),
                'Unexpected Gradle verification metadata schema')
    clean_text(root)
    children=list(root)
    require([x.tag for x in children]==[Q+'configuration',Q+'components'],'Unexpected metadata root sections')
    conf,components=children
    require(not conf.attrib and not components.attrib,'Unexpected metadata section attributes')
    clean_text(conf);clean_text(components)
    # Explicit strict checksum-only contract. No trusted-artifact regex,
    # trusted-key/ignored-key/alternate signature or disabled metadata path.
    settings=list(conf)
    require([x.tag for x in settings]==[Q+'verify-metadata',Q+'verify-signatures']
            and all(not x.attrib and not list(x) and not (x.tail or '').strip() for x in settings)
            and (settings[0].text or '').strip()=='true' and (settings[1].text or '').strip()=='false',
            'Expected strict metadata-inclusive checksum-only configuration')
    seen_components=set();artifacts={}
    for component in components:
        require(component.tag==Q+'component' and set(component.attrib)=={'group','name','version'},
                'Unexpected component verification entry')
        clean_text(component)
        identity=exact_coord([component.get(k) for k in ('group','name','version')])
        require(identity not in seen_components and len(component)>0,'Duplicate or empty component verification entry')
        seen_components.add(identity)
        for artifact in component:
            require(artifact.tag==Q+'artifact' and set(artifact.attrib)=={'name'},'Unexpected artifact verification entry')
            clean_text(artifact);key=exact_coord([*identity,artifact.get('name')])
            require(key not in artifacts and len(artifacts)<preflight.MAX_FILES,'Duplicate or excessive artifact verification entry')
            checks=list(artifact)
            require(len(checks)==1 and checks[0].tag==Q+'sha256','Exactly one SHA-256 per artifact required; no alternative or weaker verification')
            checksum=checks[0];clean_text(checksum)
            require(not list(checksum) and 'value' in checksum.attrib and set(checksum.attrib)<={'value','origin','reason'}
                    and all(len(v)<=2048 for v in checksum.attrib.values()) and preflight.HEX64.fullmatch(checksum.get('value'))
                    and checksum.get('value')!='0'*64,'Unexpected SHA-256 verification entry')
            artifacts[key]=checksum.get('value')
    require(artifacts,'No actual reviewed artifact checksum entries')
    return artifacts


def observed_artifacts(observation):
    rows=observation['inputs']['gradle']['artifacts'];result={}
    for row in rows:
        parts=row['coordinate'].split('/')
        require(len(parts)==3,'Unexpected observed Maven coordinate')
        key=exact_coord([*parts,row['file']])
        require(key not in result and preflight.HEX64.fullmatch(row['sha256']),'Unexpected observed artifact checksum')
        result[key]=row['sha256']
    return result


def cover(left,right,source,metadata,expected_sha):
    # Existing first-principles exact source/input manifest validator is the
    # only input equivalence gate; do not accept merely matching JSON hashes.
    equal=preflight.compare(left,right,source)
    reviewed=parse_metadata(metadata,expected_sha)
    a=observed_artifacts(left);b=observed_artifacts(right)
    require(a==b==reviewed,'Reviewed verification metadata must exactly cover both dedicated observed artifact inventories')
    return {'schema':1,'scope':SCOPE,'source':source,
            'input_manifest_sha256':equal['input_manifest_sha256'],
            'metadata_sha256':preflight.sha(metadata),'expected_metadata_sha256_declared':expected_sha,
            'checked_artifact_count':len(reviewed),'exact_checksum_coverage_observed':True,
            'verified_metadata_inclusive_checksum_only':True,
            'independent_upstream_artifact_provenance_verified':False,
            'actual_complete_dependency_graph_verified':False,'actual_gradle_dependency_lock_verified':False,
            'actual_gradle_strict_build_verification_verified':False,'independent_builder_provenance_verified':False,
            'offline_build_verified':False,'developer_signature_verified':False,
            'admitted':False,'publication_authorized':False}


def read_metadata(path):
    require(path.is_file() and not path.is_symlink() and 0<path.stat().st_size<=MAX_XML,'Expected bounded reviewed verification metadata')
    fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW)
    with os.fdopen(fd,'rb') as f:
        before=os.fstat(f.fileno());raw=f.read(MAX_XML+1);after=os.fstat(f.fileno())
    require(0<len(raw)<=MAX_XML and before.st_size==after.st_size==len(raw) and before.st_mtime_ns==after.st_mtime_ns,
            'Reviewed metadata changed or exceeded bound')
    return raw


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--held-checksum-coverage',required=True,action='store_true')
    p.add_argument('--source',required=True);p.add_argument('--builder-a',required=True,type=Path);p.add_argument('--builder-b',required=True,type=Path)
    p.add_argument('--reviewed-metadata',required=True,type=Path);p.add_argument('--expected-metadata-sha256',required=True)
    p.add_argument('--receipt',required=True,type=Path);a=p.parse_args()
    try:
        synthetic.held_host_environment(os.environ)
        runner=Path(os.environ['RUNNER_TEMP']).resolve(strict=True)
        gate.clean_source(a.source);_,policy=gate.policy(gate.ROOT)
        require(policy['apksigcopier_tool'] is None,'Production tool pin must remain held')
        left=synthetic.private_local(a.builder_a,runner);right=synthetic.private_local(a.builder_b,runner)
        metadata=synthetic.private_local(a.reviewed_metadata,runner)
        require(not os.path.samefile(left,right) and not os.path.samefile(left,metadata) and not os.path.samefile(right,metadata),
                'Separate actual preflight observations and reviewed metadata required')
        parent=a.receipt.parent.resolve(strict=True)
        require(parent.is_relative_to(runner) and a.receipt.parent.absolute()==parent and not a.receipt.exists() and not a.receipt.is_symlink(),
                'Expected new private hosted receipt')
        row=cover(preflight.read_receipt(left),preflight.read_receipt(right),a.source,read_metadata(metadata),a.expected_metadata_sha256)
        preflight.write_receipt(a.receipt,row)
    except (ValueError,OSError,KeyError,TypeError,AttributeError,subprocess.SubprocessError):p.error('Held Gradle checksum coverage rejected; no qualification or admission.')
    print('Held exact checksum coverage observation only; dependency provenance, complete graph, offline build and admission unverified.')


if __name__=='__main__':main()
