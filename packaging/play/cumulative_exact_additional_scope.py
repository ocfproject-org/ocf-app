# SPDX-License-Identifier: Apache-2.0
"""PROPOSAL: exact historical additive Play scope, not a current admission.

Only independently reviewed actual historical occurrences below. No wildcard,
filename classifier, current-release exclusion, or changed official history.
Product and control must carry the same approved exact manifest bytes. Existing
historical scope is retained verbatim and any overlap is refused.
"""
from publisher import Hold, decode, require, sha, canonical
import re

DIRECTORY='release-notes/play-cumulative-exact-additional-scope'
VERSION=re.compile(r'0[.]1[.]0-alpha[.]([1-9][0-9]{0,8})\Z')
MAX_BYTES=32768
LOCALES={'en-US','es','pt-BR','fr','zh-Hans'}
# Full exact source/chapter/index/digest/reason allowlist; reviewers must
# approve any additional literal as its own source-bound policy change.
REVIEWED={'0.1.0-alpha.379': {'schema': 1, 'scope': 'reviewed-exact-additional-historical-play-scope', 'version': '0.1.0-alpha.379', 'source': 'cc9e718b54310b6b5128740a0347ab3253715cf8', 'previous': '548f10a2c9c5435357e1c8f3b89cc8282fb9c1e2', 'source_sha256': 'df4abc901a362defb92febd2f373593619a360a5733f2fe621491439ce12f8c9', 'excluded': [{'index': 6, 'reason': 'release-infrastructure-only', 'source_fragment': {'name': 'fix-guided-release-successor-qualification.txt', 'source_sha256': '50e7f8fd9430dec7d11d82cea1bc9adaf02be3e84c53c064bb8490ede3e1d6e1'}, 'original_sha256': {'en-US': '7f35f1bbf8fa8e11af378cf717a8e80ca6e97ac5e9ce8b45155b4714e69e24a6', 'es': '28e432fdbbfb796955758873ea7aeb998de1c7a98cf37a261f04c1aafc2b4244', 'fr': 'a2ab863f3fd774ccda91090381a19cd60dd66174771c4126519349877a52b8f2', 'pt-BR': '20e3d5f8b097acf0da94ea4d3c59ef4bf1ea7425a92c4627f6ede412d7e11efd', 'zh-Hans': 'd62f47ecd91a1ad7291f91b3f7083b3fe9150371a3c7e6be960eec2dc2fb3452'}}]}, '0.1.0-alpha.382': {'schema': 1, 'scope': 'reviewed-exact-additional-historical-play-scope', 'version': '0.1.0-alpha.382', 'source': '96ad3c52daab0d46a57e0e66709d0f7b0248b51b', 'previous': '3bf1f0387c89dd0f5d0566d0ca9d144892f4a95c', 'source_sha256': 'b56b35a87df4459a90d4976346eeccd80bab03f5dba7ec83e5a5698d7453d6d7', 'excluded': [{'index': 2, 'reason': 'local-qualification-only', 'source_fragment': {'name': 'install-local-sources-package-qualification.txt', 'source_sha256': 'acd41c455a179ce650c7e5f6830efa6d1666a8abfb385d37233a627911bda87e'}, 'original_sha256': {'en-US': '50956a11d40a640928a4334c418f563bf5086e9ea0f660f3f6bc67d1b50474c0', 'es': 'dd361e22c7e1c52da22ea4d23c8cd8a358b5166c30ca7b2de65885aa3cdf9acf', 'fr': 'ba63dbe9e0c4ac82a5a9aa489f1dfe3047bb1fd767e289da1b3e4a3dd3f84f2e', 'pt-BR': '018f4a02f209b0f683ce8455bbf5d612dfccaf60b0944a5d9bbcc1f2085eacd9', 'zh-Hans': '32a26a6b384c85b4da99c2cb8184ff7fe89696e96f8352b2bd54e6bb11610738'}}]}, '0.1.0-alpha.386': {'schema': 1, 'scope': 'reviewed-exact-additional-historical-play-scope', 'version': '0.1.0-alpha.386', 'source': 'b6eaf9cfc450e9956918d0f54474f368533e62d5', 'previous': '96ad3c52daab0d46a57e0e66709d0f7b0248b51b', 'source_sha256': '401514f1ce0714ee4a73463ab32bc06bb57bfb8adb911d8875c20470f57ac91a', 'excluded': [{'index': 3, 'reason': 'apple-only', 'source_fragment': {'name': 'fix-apple-queue-publication-parity.txt', 'source_sha256': '68545900e5edafab18e294f94161be8b02d214f88878a9bd58ddef416d04a45f'}, 'original_sha256': {'en-US': '3140f9175fccb31d0f7f75e6a7dfd0520e9a35c64760e52f30f2a1ef4488f5fa', 'es': 'd01bac9919ea65b3df36708be3190e14cfdae23d171713b0fc55652c4760ef6d', 'fr': 'c3d403e34eecfec71c943f88ca20e04d515e881ee413f451cca15a1f6e282ccf', 'pt-BR': '36eeb4350c9344337c3e0b98aadad2fbd60d87a32a5e87edb275c86bed74fbb8', 'zh-Hans': '96663937ef4b6694fbe3ff6e88fe7b19fb48c2332c3ab89230ba6197c115d4bd'}}, {'index': 4, 'reason': 'release-note-infrastructure-only', 'source_fragment': {'name': 'fix-play-cumulative-note-review.txt', 'source_sha256': '5a1e16a8033cafc29c3a7916bbdda7bb493a7ae5354c6ede93c4dfbbe29f748a'}, 'original_sha256': {'en-US': '5c57898a285a3f5bb771b9ed237073ac9c78f559e9f4cc408c8fa92250d7c774', 'es': '81f95000a7377c55c6276fe3e23f1819069affe514024eee827019fc14c6347f', 'fr': '27203ac37e4d2315ed99830d7d4b3cb0303dc81dd92b1b1b84d0e3223510ac10', 'pt-BR': 'a6d7fbc6fba03495e5b572421b2c8d89987ae3718b7b7bfa8995b5c545237227', 'zh-Hans': '94c7cd6d2d602bc29b297b5e4b45f93be9adf005ca4ba584a0b251b228b4ec37'}}, {'index': 6, 'reason': 'release-infrastructure-only', 'source_fragment': {'name': 'fix-reviewed-merge-metadata.txt', 'source_sha256': '4800a69fb70a6c09e23daaf67408a4c21e72fa1c519adebdac3c55d775e97615'}, 'original_sha256': {'en-US': 'd0302384abb24f2a109f7a100accfa4af1e3719cfd066a26924944384bd12e11', 'es': '72eb10596b1b9ec50b3123601f8e1a407667ffb1e4ca17ad33e57bc307c1f7ab', 'fr': '69b34faa7676b2072532fe267b2761f479c1a2a70721601c9a0c67936fae4e9b', 'pt-BR': 'bd901c0f3d91846a1d05081e200db783496f86830412b638ce90365dc6cf4835', 'zh-Hans': '05b8bab75fce8e13967ddf90a388ff4588fbbc44dbcaed33f7b04094af272cef'}}]}}

# Exact publicly verified .392: Apple dispatch/floor and Windows packaging only.
REVIEWED['0.1.0-alpha.392'] = {'excluded': [{'index': 2,
               'original_sha256': {'en-US': '2a0a52ec6d2549a6f8c8bdd72c89e2e88a57b44090c0f41b68bb1b682d077484',
                                   'es': 'c2268a76c96d576862f3ec8a693d709c6e3f4381b77dbfd929329a201a11cca6',
                                   'fr': '706bb633dc0fa898e090f3316e5540d0c1528bee9355efdba952be427dfe8db5',
                                   'pt-BR': '9a1d6ba6e8318eb75113a15ae9114ad85c3ff82ad80c0ccaf10cd58b418b4d52',
                                   'zh-Hans': 'cf1d5b58d49e65698ad70c5604d3f79294a4aa5ae602b3a1cb88e9e344f2240b'},
               'reason': 'apple-only',
               'source_fragment': {'name': 'fix-apple-dispatch-receipt-recovery.txt',
                                   'source_sha256': 'fe5a87782cf375be87cc1a87c9aef47311f4f6d1c4a484bc8c96315757e18ee3'}},
              {'index': 3,
               'original_sha256': {'en-US': '72c97902e5081b3446987f7adf1609fc5443d82e177ecb6361daa37e1bf85f57',
                                   'es': '6f37926eeb3643901b20c68c3ba66e7738a440e06e85ee10001fe233f01dc708',
                                   'fr': '80ef9b426cf2cf45e4b9f34fdc02a0a0fb0f787db415099d5d5710be29f9f41f',
                                   'pt-BR': '8da96bb566b1f297bfd8fc56477a8b1e49f28a57666a8ee36dcb411eab165dce',
                                   'zh-Hans': '35328d2becc5dec29fa053417111a1507dde4cd7b7c0494e8029a5a1dbc1ca54'},
               'reason': 'windows-only',
               'source_fragment': {'name': 'fix-windows-mega-native-proof-isolation.txt',
                                   'source_sha256': 'f32d25a8d289deb2d8ef7b3c532c31c340668c88241eddd737253afc00f38731'}},
              {'index': 5,
               'original_sha256': {'en-US': '3e7f097d34acc90b3b42d05c5951e66c63c97427ebbf0e864d3a0d7c214696b0',
                                   'es': '648ebd880e3a7b0bc7056476fd90e41685bc3d8d88b2d7b487b1c74133fc2e3f',
                                   'fr': '79e6289c38d4e283c84f90a60c9ad5f8928eb2e31718f73617f1f5917ba57cf1',
                                   'pt-BR': '5c29fd78c925859471e65fbb8045cec793b1a2dd67e6b7485afa8f7f4fef18f4',
                                   'zh-Hans': '66282c5ea6efcbcebb220cc97db98e158a3df9deeb558bddda52d523d97395e2'},
               'reason': 'apple-only',
               'source_fragment': {'name': 'install-apple-389-parity-floor.txt',
                                   'source_sha256': '73a587868ccd2643f9a3bda15e8e194b1c006712cb753a7f47bc1a531496b540'}}],
 'previous': '38c19c15390b97b52b27412696a0c6d36ebc7969',
 'schema': 1,
 'scope': 'reviewed-exact-additional-historical-play-scope',
 'source': '4c5727fbb049f2ae4ff5225c3e03bec43fc03512',
 'source_sha256': '61b9813ed95726612aea56c606bb9ca06eb0eecfa382e55d796635cf07d41d4d',
 'version': '0.1.0-alpha.392'}

def validate(raw,entry,target,source,packs,primary,*,localized,fragment_proof):
    require(isinstance(raw,bytes) and 0<len(raw)<=MAX_BYTES,'Invalid exact additional scope size')
    try: review=decode(raw)
    except (ValueError,UnicodeError): raise Hold('Malformed exact additional scope') from None
    old,new=VERSION.fullmatch(entry.version),VERSION.fullmatch(target)
    require(old and new and int(old[1])<int(new[1]),'Additional scope cannot exclude current/future release')
    require(entry.version in REVIEWED and canonical(review)==canonical(REVIEWED[entry.version]), 'Unreviewed exact additional scope or altered field')
    require(entry.source==review['source'] and entry.previous==review['previous'],'Immutable release source/baseline changed')
    parsed=localized.parse_release_notes(entry.markdown); original=source.get(entry.version)
    require(set(parsed)=={entry.version} and original==parsed[entry.version] and original['title']==entry.version+' — public prerelease','Exact historical chapter differs')
    fp=localized.fingerprint(original['title'],original['blocks'])
    require(fp==review['source_sha256'] and set(packs)==LOCALES-{'en-US'},'Exact chapter fingerprint or locale set differs')
    blocks={'en-US':original['blocks']}
    for lang,pack in packs.items():
        localized.validate(source,pack,lang,[entry.version]); blocks[lang]=pack['notes'][entry.version]['blocks']
    indices=[i for i,b in enumerate(blocks['en-US']) if b.startswith('• ')]
    require(all([i for i,b in enumerate(blocks[lang]) if b.startswith('• ')]==indices for lang in blocks),'Exact locale alignment differs')
    prior=[] if primary is None else primary['excluded'];seen={r['index'] for r in prior}
    require(primary is None or primary['source_sha256']==fp and len(seen)==len(prior),'Original scope identity or unique exclusions differ')
    added=[]
    for row in review['excluded']:
        idx=row['index'];require(idx in indices and idx not in seen,'Additional scope overlaps existing or unreviewed index');seen.add(idx)
        values={lang:text[idx] for lang,text in blocks.items()}
        require(row['original_sha256']=={lang:sha(v.encode('utf-8')) for lang,v in values.items()},'Additional scope original locale text differs')
        ref={'source':entry.source,'version':entry.version,'source_sha256':fp,'index':idx};selector=row['source_fragment']
        proof=fragment_proof.verify_fragment(selector,ref,values)
        require(isinstance(proof,dict) and proof.get('reference')==ref and proof.get('previous')==entry.previous and proof.get('fragment')==selector['name'] and proof.get('fragment_sha256')==selector['source_sha256'],'Exact immutable reviewed fragment proof missing')
        added.append({**row,'source_review':proof})
    return {'schema':1,'scope':'reviewed-combined-historical-play-scope','version':entry.version,'source':entry.source,'previous':entry.previous,'source_sha256':fp,'prior_scope':primary,'additional_manifest_sha256':sha(raw),'excluded':sorted(prior+added,key=lambda r:r['index'])}


def load(product,control,entry,target,source,packs,primary,*,localized,regular_read,fragment_proof):
    require(VERSION.fullmatch(entry.version),'Unsafe additional scope version')
    relative=f'{DIRECTORY}/{entry.version}.json'
    def present(root):
        cursor=root; require(not cursor.is_symlink(),'Unsafe additional scope root')
        for part in relative.split('/'):
            cursor=cursor/part; require(not cursor.is_symlink(),'Unsafe additional scope path')
            if cursor.exists() and cursor!=root/relative:require(cursor.is_dir(),'Unsafe additional scope directory')
        return cursor.exists()
    pp,cp=present(product),present(control)
    if not pp and not cp:return primary
    require(pp and cp,'Additional scope product/control counterpart missing')
    try:
        raw=regular_read(product,relative,MAX_BYTES); other=regular_read(control,relative,MAX_BYTES)
    except (OSError,ValueError):raise Hold('Missing or unsafe additional scope manifest') from None
    require(raw==other,'Additional scope product/control bytes differ')
    return validate(raw,entry,target,source,packs,primary,localized=localized,fragment_proof=fragment_proof)
