#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Review-only #634 synthetic Linux actual package and rollback; no publishing."""
import argparse,json,os,runpy
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
G=runpy.run_path(str(ROOT/'packaging/guided-desktop-ordinary-review.py'));M=G['M'];require=G['require']

def verify(source,notes):
    require(G['review_only_scope'](ROOT,source,'linux',os.environ),'exact held Linux-only review scope required')
    version='0.1.0-alpha.9000';held=Path(os.environ['RUNNER_TEMP'])/'ocf-held-guided-package-linux'
    package=held/f'ocf-held-guided_{version}_linux_amd64.deb'
    build_raw=M['bounded'](held/'package-build-result.json',32768);review_raw=M['bounded'](held/'build-review.json',32768)
    review=json.loads(review_raw);runtime=json.loads(M['bounded'](held/'package-runtime-result.json',32768))
    record=G['exact_package_review'](package,build_raw,review_raw,runtime,source=source,version=version,platform='linux')
    G['validate_source_inputs'](ROOT,review,M['bounded'](held/'dependency-receipt',32768))
    G['validate_linux_rollback'](json.loads(M['bounded'](held/'rollback-result.json',2048)),source,version,M['hash_file'](package))
    gate=runpy.run_path(str(ROOT/'packaging/regular-locale-payload.py'))
    locale=gate['receipt'](gate['load_pins'](),'github-linux-deb',source,version,9000)
    notes_hash=M['hash_file'](notes)
    require(review['locale_receipt_sha256']==gate['sha'](gate['encode'](locale)) and review['frozen_changelog_sha256']==notes_hash,'reviewed synthetic locale/history differs')
    os.environ['OCF_REQUIRE_BUNDLED_SNAPSHOT']='true';os.environ['OCF_BUNDLED_SHA256']=notes_hash
    verifier=runpy.run_path(str(ROOT/'packaging/verify-release-candidate.py'))
    # Same independent archive inspection as ordinary protected publication,
    # but never call its promotion stage or treat local bytes as hosted artifact origin.
    verifier['inspect_deb'](package,version,(ROOT/'CHANGELOG.md').read_text(encoding='utf-8'),locale,review)
    record.update(schema=1,kind='held-ordinary-linux-current-package-review',synthetic=True,actual_rollback_verified=True,
                  independent_package_members_verified=True,hosted_publication_artifact_origin_verified=False,
                  physical_device_qualification=False,production_admission=False)
    with (held/'ordinary-linux-review-result.json').open('xb') as f:f.write(M['canonical'](record))
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('source');p.add_argument('notes',type=Path);a=p.parse_args();verify(a.source,a.notes)
