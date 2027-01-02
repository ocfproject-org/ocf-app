#!/usr/bin/env python3
"""Reconcile the tracked changelog from attested-by-receipt published App notes.

Read-only with respect to GitHub. Output a deterministic Markdown file for a
normal protected-branch PR; never edit a release or a draft.
"""
import argparse
import hashlib
from importlib import import_module
import json
from pathlib import Path
import re
import subprocess
import sys
from bundled_history_snapshot import replay_bundled_changelog
from public_release_history import verified_entry
from release_plan_receipt import PREFIX
import reviewed_release_fragments as review

notes=import_module('check-localized-release-notes')
MAINTENANCE=['Test release.','Installation and updates','• Maintenance release. No user-facing app changes.']
TEMPLATE_VERSION='0.1.0-alpha.293'
PACK_PATHS={locale:f'assets/help/release-notes-{locale}.json' for locale in notes.SUPPORTED}
FEATURE_TEMPLATE_PATH='release-notes/localized-chapters.json'
REPO='ocfproject-org/ocf-app'
TAG=re.compile(r'v0\.1\.0-alpha\.([1-9][0-9]{0,8})')
HEADING=re.compile(r'(?m)^## (0\.1\.0-alpha\.([1-9][0-9]{0,8}))(?=\s|$)[^\n]*\n')


def sections(text):
    starts=list(re.finditer(r'(?m)^## [^\n]*\n',text))
    if not starts: raise ValueError('Missing changelog sections')
    intro=text[:starts[0].start()].rstrip()
    rows={};unreleased=[]
    for j,m in enumerate(starts):
        block=text[m.start():starts[j+1].start() if j+1<len(starts) else len(text)].rstrip()
        v=HEADING.match(m[0])
        if v:
            number=int(v[2])
            if number in rows: raise ValueError('Duplicate changelog version')
            rows[number]=block
        elif m[0]=='## Unreleased\n':unreleased.append(block)
        else: raise ValueError('Unexpected changelog section')
    if len(unreleased)!=1: raise ValueError('Expected exactly one Unreleased section')
    return intro,unreleased[0],rows


def reconcile(tracked,releases,tag_commits,first_parents):
    intro,unreleased,old=sections(tracked)
    eligible={}; parents=set(first_parents)
    for r in releases:
        tag=r.get('tag_name'); match=TAG.fullmatch(tag or '')
        source=tag_commits.get(tag)
        if not match or r.get('draft') is not False or not r.get('published_at') or source not in parents: continue
        if PREFIX not in (r.get('body') or ''): continue # historical manual entries remain in tracked seed
        n=int(match[1]);entry=verified_entry(r,source)
        if n in eligible: raise ValueError('Duplicate published release')
        eligible[n]=(r,entry)
    if not eligible: raise ValueError('No exact published frozen releases')
    newest=max(eligible);release,entry=eligible[newest]
    marker=[l for l in release['body'].splitlines() if l.startswith(PREFIX)]
    if len(marker)!=1: raise ValueError('Missing frozen plan')
    snapshot=replay_bundled_changelog(release['body'],marker[0]);_,_,frozen=sections(snapshot.decode('utf-8'))
    if newest not in frozen or any(n>newest for n in frozen): raise ValueError('Frozen history has incorrect latest version')
    # Existing tracked chapters are editorial authority. Never rewrite them.
    additions={}
    for n,(r,e) in eligible.items():
        if n in old: continue
        # A late earlier publication may not have reached the newest snapshot.
        # Its exact public note receipt is still independently verified.
        additions[n]=frozen.get(n,e.markdown.rstrip())
        if not additions[n].startswith(f'## 0.1.0-alpha.{n} — public prerelease\n'):
            raise ValueError('Unpublished or mislabeled release chapter')
    if not additions: return tracked, newest, entry.source, hashlib.sha256(snapshot).hexdigest(),0
    result='\n\n'.join([intro,unreleased,*[({**old,**additions})[n] for n in sorted(set(old)|set(additions),reverse=True)]])+'\n'
    _,_,check=sections(result)
    if any(check[n]!=block for n,block in old.items()):raise ValueError('Existing history was modified')
    return result,newest,entry.source,hashlib.sha256(snapshot).hexdigest(),len(additions)


def parse_feature_templates(raw):
    """Optional reviewed whole-chapter templates; never infer a feature translation."""
    data=json.loads(raw,object_pairs_hook=notes._unique_object)
    if (not isinstance(data,dict) or set(data)!={'schema','chapters'} or
            type(data['schema']) is not int or data['schema']!=1 or
            not isinstance(data['chapters'],list)):
        raise ValueError('Invalid localized chapter review manifest')
    templates={}
    reviewed_bullets={}
    def valid_blocks(blocks):
        return isinstance(blocks,list) and bool(blocks) and all(
            isinstance(b,str) and b.strip()==b and bool(b) for b in blocks)
    for chapter in data['chapters']:
        if not isinstance(chapter,dict) or set(chapter)!={'source_sha256','blocks','locales'}:
            raise ValueError('Invalid localized chapter receipt')
        blocks=chapter['blocks']
        if not valid_blocks(blocks) or blocks==MAINTENANCE:
            raise ValueError('Invalid reviewed English chapter shape')
        digest=notes.fingerprint('public prerelease',blocks)
        if chapter['source_sha256']!=digest or digest in templates:
            raise ValueError('Invalid or duplicate localized chapter source receipt')
        locales=chapter['locales']
        if not isinstance(locales,dict) or set(locales)!=set(notes.SUPPORTED):
            raise ValueError('Reviewed chapter must supply all four locales')
        for locale,entry in locales.items():
            if (not isinstance(entry,dict) or set(entry)!={'title_suffix','blocks'} or
                    not isinstance(entry['title_suffix'],str) or
                    not entry['title_suffix'].startswith('— ') or
                    entry['title_suffix'].strip()!=entry['title_suffix'] or
                    '\n' in entry['title_suffix'] or '\r' in entry['title_suffix'] or
                    not valid_blocks(entry['blocks']) or len(entry['blocks'])!=len(blocks)):
                raise ValueError(f'Invalid reviewed {locale} chapter shape')
        # A moving published baseline can require either an individual
        # chapter or an exact aggregate of several commits. Never allow
        # a second reviewed chapter to change the translation of a bullet.
        chapter_bullets=set()
        for index,block in enumerate(blocks):
            if not block.startswith('• '):
                continue
            if block in chapter_bullets:
                raise ValueError('Duplicate reviewed bullet in one chapter')
            chapter_bullets.add(block)
            translated=tuple(locales[locale]['blocks'][index] for locale in notes.SUPPORTED)
            if any(not value.startswith('• ') for value in translated):
                raise ValueError('Reviewed localized bullet shape changed')
            if block in reviewed_bullets and reviewed_bullets[block]!=translated:
                raise ValueError('Overlapping reviewed chapter bullet translations disagree')
            reviewed_bullets[block]=translated
        templates[digest]=chapter
    return templates


class ReviewedTemplates(dict):
    def __init__(self, chapters, fragments):
        super().__init__(chapters)
        self.fragments = fragments
        # Exact legacy whole-chapter replay and composed fragment replay
        # must remain equivalent for any shared literal. Reject conflicts
        # here too, including when the exact legacy chapter would otherwise
        # take precedence over the fragment composition path.
        reviewed = {"• " + record["text"]: record for record in fragments.values()}
        for chapter in chapters.values():
            for index, block in enumerate(chapter["blocks"]):
                record = reviewed.get(block)
                if record is not None and any(
                        chapter["locales"][locale]["blocks"][index] !=
                        "• " + record["locales"][locale] for locale in notes.SUPPORTED):
                    raise ValueError("Reviewed fragment and legacy chapter translations disagree")


def load_feature_templates(root):
    path=root/FEATURE_TEMPLATE_PATH
    if path.is_symlink() or path.parent.is_symlink():
        raise ValueError('Refusing symlinked localized chapter review manifest')
    if not path.exists():
        return ReviewedTemplates({}, review.load(root))
    if not path.is_file() or path.stat().st_size>4*1024*1024:
        raise ValueError('Invalid localized chapter review manifest file')
    return ReviewedTemplates(parse_feature_templates(path.read_bytes()), review.load(root))


def reconcile_pack(markdown, raw, locale, features=None):
    """Add exact maintenance or explicitly reviewed whole feature chapters."""
    source=notes.parse_release_notes(markdown)
    pack=json.loads(raw,object_pairs_hook=notes._unique_object)
    missing=[v for v in source if v not in pack['notes']]
    if not missing:
        notes.validate(source,pack,locale)
        return raw
    template=pack['notes'][TEMPLATE_VERSION]
    original_template={'title':TEMPLATE_VERSION+' — public prerelease','blocks':MAINTENANCE}
    notes.validate({TEMPLATE_VERSION:original_template},pack,locale)
    additions={}
    for version in missing:
        original=source[version]
        if original == {'title':version+' — public prerelease','blocks':MAINTENANCE}:
            localized_title=template['title'].replace(TEMPLATE_VERSION,version,1)
            localized_blocks=template['blocks']
        else:
            reviewed=(features or {}).get(notes.fingerprint('public prerelease',original['blocks']))
            if original['title']!=version+' — public prerelease':
                raise ValueError(f'{version}: missing reviewed {locale} public release translation')
            entry = (reviewed['locales'][locale] if reviewed and reviewed['blocks']==original['blocks']
                     else review.translate(original['blocks'], getattr(features, 'fragments', {}), locale, (features or {}).values()))
            if entry is None:
                raise ValueError(f'{version}: missing reviewed {locale} feature translation')
            localized_title=version+' '+entry['title_suffix']
            localized_blocks=entry['blocks']
        additions[version]={'title':localized_title,
                            'source_sha256':notes.fingerprint(original['title'],original['blocks']),
                            'blocks':localized_blocks}
    pack['notes']={**additions,**pack['notes']}
    notes.validate(source,pack,locale)
    return (json.dumps(pack,ensure_ascii=False,indent=2)+'\n').encode()


def is_reconciliation(git,before,after):
    """Suppress a release only for root history and exact additive locale sync."""
    if not all(re.fullmatch(r'[0-9a-f]{40}',v) for v in (before,after)):return False
    try:
        changed=set(git('diff','--name-only',before,after).decode().splitlines())
        if 'CHANGELOG.md' not in changed or not changed<= {'CHANGELOG.md',*PACK_PATHS.values()}:return False
        previous=git('show',before+':CHANGELOG.md').decode()
        current=git('show',after+':CHANGELOG.md').decode()
        i,u,old=sections(previous);j,v,new=sections(current)
        if (i,u)!=(j,v) or not old.keys()<new.keys() or any(new[n]!=b for n,b in old.items()):return False
        try:
            raw=git('show',before+':'+FEATURE_TEMPLATE_PATH)
        except (subprocess.CalledProcessError,KeyError):
            raw=None # Optional manifest may not exist in historical source.
        chapters=parse_feature_templates(raw) if raw is not None else {}
        try:
            fragments=review.check_bytes(review.parse(git('show',before+':'+review.REVIEW_PATH)),
                                         lambda path: git('show',before+':'+path))
        except (subprocess.CalledProcessError,KeyError):
            fragments={}
        features=ReviewedTemplates(chapters, fragments)
        for locale,path in PACK_PATHS.items():
            prior=git('show',before+':'+path)
            if reconcile_pack(current,prior,locale,features)!=git('show',after+':'+path):return False
        return True
    except (ValueError,KeyError,OSError,subprocess.CalledProcessError):
        return False


APPLE_COPYRIGHT_FRAGMENT='install-apple-copyright-draft.txt'
APPLE_COPYRIGHT_PATHS=frozenset({
    '.github/workflows/apple-store-required-metadata.yml',
    'packaging/apple/store-required-metadata.py',
    'packaging/apple/tests/test_store_required_metadata.py',
    'release-notes/fragments/'+APPLE_COPYRIGHT_FRAGMENT,
    'release-notes/localized-fragments.json',
})
APPLE_COPYRIGHT_ROUTE_PATHS=frozenset({
    '.github/workflows/app-release-candidates.yml',
    'packaging/play/admission.py',
    'packaging/sync-repository-changelog.py',
    'packaging/tests/test_apple_metadata_no_release.py',
})


def is_apple_copyright_only(git,before,after):
    """Exact metadata-only source scope; no app installer or catalog change."""
    if not all(re.fullmatch(r'[0-9a-f]{40}',v) for v in (before,after)):return False
    try:
        changed=set(git('diff','--no-renames','--name-only',before,after).decode().splitlines())
        # Require the exact metadata update, with only the narrow routing
        # implementation itself permitted as extra source-only changes.
        if not APPLE_COPYRIGHT_PATHS<=changed<=APPLE_COPYRIGHT_PATHS|APPLE_COPYRIGHT_ROUTE_PATHS:return False
        old=json.loads(git('show',before+':release-notes/localized-fragments.json'))
        new=json.loads(git('show',after+':release-notes/localized-fragments.json'))
        if set(old)!=set(new) or old['schema']!=new['schema']:return False
        a,b=old['fragments'],new['fragments']; key=APPLE_COPYRIGHT_FRAGMENT
        if key in a or set(b)!=set(a)|{key} or any(b[k]!=v for k,v in a.items()):return False
        note=git('show',after+':release-notes/fragments/'+key)
        row=b[key]
        if row['source_sha256']!=hashlib.sha256(note).hexdigest() or row['text']!=note.decode().strip():return False
        if set(row['locales'])!={'es','pt-BR','fr','zh-Hans'} or not all(isinstance(x,str) and x.strip() for x in row['locales'].values()):return False
        # Independently ensure all metadata sources remain present (no deletion).
        for path in changed:git('show',after+':'+path)
        return True
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError):return False


TVOS_PROOF_FRAGMENT='install-tvos-private-signed-proof.txt'
TVOS_PROOF_CONTROL_PATHS=frozenset({
    '.github/workflows/apple-tvos-release-draft-fixtures.yml',
    '.github/workflows/apple-tvos-store-autonomous.yml',
    'packaging/apple/tests/test_tvos_release_draft.py',
    'packaging/apple/tvos-release-draft/README.md',
    'packaging/apple/tvos-release-draft/admission.py',
    'packaging/apple/tvos-release-draft/policy.json',
    'packaging/apple/tvos-release-draft/profile-provider-receipt.json',
    'packaging/apple/tvos-release-draft/proof-build-review.json',
    'packaging/apple/tvos-release-draft/proof-privacy-review.json',
    'packaging/apple/tvos-release-draft/signing.sh',
    'release-notes/fragments/'+TVOS_PROOF_FRAGMENT,
    'release-notes/localized-fragments.json',
})
TVOS_PROOF_ROUTE_PATHS=frozenset({'packaging/sync-repository-changelog.py',
    'packaging/tests/test_tvos_proof_no_release.py'})


def is_tvos_private_proof_only(git,before,after):
    """A control-only private TV signing proof is not an app release."""
    if not all(re.fullmatch(r'[0-9a-f]{40}',v) for v in (before,after)):return False
    try:
        changed=set(git('diff','--no-renames','--name-only',before,after).decode().splitlines())
        if not TVOS_PROOF_CONTROL_PATHS<=changed<=TVOS_PROOF_CONTROL_PATHS|TVOS_PROOF_ROUTE_PATHS:return False
        old=json.loads(git('show',before+':release-notes/localized-fragments.json'))
        new=json.loads(git('show',after+':release-notes/localized-fragments.json'))
        if set(old)!=set(new) or old['schema']!=new['schema']:return False
        a,b=old['fragments'],new['fragments']; key=TVOS_PROOF_FRAGMENT
        if key in a or set(b)!=set(a)|{key} or any(b[k]!=v for k,v in a.items()):return False
        note=git('show',after+':release-notes/fragments/'+key);row=b[key]
        if row['source_sha256']!=hashlib.sha256(note).hexdigest() or row['text']!=note.decode().strip():return False
        if set(row['locales'])!={'es','pt-BR','fr','zh-Hans'} or not all(isinstance(x,str) and x.strip() for x in row['locales'].values()):return False
        policy=json.loads(git('show',after+':packaging/apple/tvos-release-draft/policy.json'))
        if not (policy.get('proof_only') is True and policy.get('upload_admitted') is False
                and policy.get('signed_proof') is None and policy.get('final_privacy_review_sha256') is None):return False
        workflow=git('show',after+':.github/workflows/apple-tvos-store-autonomous.yml').decode()
        if 'OCF_TVOS_MODE: proof' not in workflow or "APPLE_TVOS_STORE_UPLOAD_ENABLED != 'true'" not in workflow:return False
        if any(v in workflow for v in ('secrets.APPLE_UPLOAD_P8','altool --upload-app','signing.sh upload','admission.py reserve','contents: write')):return False
        for path in changed:git('show',after+':'+path)
        return True
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError):return False


TVOS_UPLOAD_FRAGMENT='install-tvos-store-upload-362.txt'
TVOS_UPLOAD_CONTROL_PATHS=frozenset({
    '.github/workflows/apple-tvos-store-autonomous.yml',
    'packaging/apple/tests/test_tvos_release_draft.py',
    'packaging/apple/tvos-release-draft/README.md',
    'packaging/apple/tvos-release-draft/admission.py',
    'packaging/apple/tvos-release-draft/provider.py',
    'packaging/apple/tvos-release-draft/signing.sh',
    'packaging/apple/tvos-release-draft/policy.json',
    'packaging/apple/tvos-release-draft/activation-review.json',
    'packaging/apple/tvos-release-draft/privacy-review.json',
    'release-notes/fragments/'+TVOS_UPLOAD_FRAGMENT,
    'release-notes/localized-fragments.json',
    'packaging/sync-repository-changelog.py',
    'packaging/tests/test_tvos_proof_no_release.py',
})


def is_exact_tvos_store_upload_control(git,before,after):
    # This is an isolated Store delivery control, not a change to any app
    # binary/source or Android/desktop release. The TV workflow is separate.
    # A different source, an unreviewed path or altered receipt never qualifies.
    if not all(re.fullmatch(r'[0-9a-f]{40}',v) for v in (before,after)):return False
    try:
        paths=set(git('diff','--no-renames','--name-only',before,after).decode().splitlines())
        if paths!=TVOS_UPLOAD_CONTROL_PATHS:return False
        directory='packaging/apple/tvos-release-draft/'
        old=json.loads(git('show',before+':'+directory+'policy.json'))
        policy=json.loads(git('show',after+':'+directory+'policy.json'))
        if not (old.get('proof_only') is True and old.get('upload_admitted') is False and
                policy.get('proof_only') is False and policy.get('upload_admitted') is True and
                old['candidate']==policy['candidate'] and old['profile_admission']==policy['profile_admission']):return False
        proof=policy['signed_proof']; candidate=policy['candidate']
        if not (proof['workflow']==before and proof['source']==candidate['source'] and
                proof['build']==candidate['build'] and type(proof['run']) is int and proof['run']>0 and
                re.fullmatch(r'[0-9a-f]{64}',proof['receipt_sha256'])):return False
        for file,key in (('activation-review.json','proof_activation_review_sha256'),('privacy-review.json','final_privacy_review_sha256')):
            raw=git('show',after+':'+directory+file)
            if hashlib.sha256(raw).hexdigest()!=policy[key]:return False
        review=json.loads(git('show',after+':'+directory+'activation-review.json'))
        if not (review['status']=='REVIEWED_UPLOAD_ONLY_ACTIVATION' and review['proof_workflow']==before and
                review['source']==candidate['source'] and review['proof_run']==proof['run'] and review['build']==candidate['build']):return False
        workflow='.github/workflows/apple-tvos-store-autonomous.yml'
        if git('show',after+':'+workflow)!=git('show',after+':'+directory+'apple-tvos-store-autonomous.yml.in'):return False
        for path,digest in review['after'].items():
            if hashlib.sha256(git('show',after+':'+path)).hexdigest()!=digest:return False
        a=json.loads(git('show',before+':release-notes/localized-fragments.json'));b=json.loads(git('show',after+':release-notes/localized-fragments.json'))
        if set(a)!=set(b) or a['schema']!=b['schema']:return False
        a,b=a['fragments'],b['fragments'];key=TVOS_UPLOAD_FRAGMENT
        if key in a or set(b)!=set(a)|{key} or any(b[k]!=v for k,v in a.items()):return False
        note=git('show',after+':release-notes/fragments/'+key);row=b[key]
        if row['source_sha256']!=hashlib.sha256(note).hexdigest() or row['text']!=note.decode().strip():return False
        if set(row['locales'])!={'es','pt-BR','fr','zh-Hans'} or not all(isinstance(x,str) and x.strip() for x in row['locales'].values()):return False
        return True
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError):return False



TVOS_363_RECOVERY_CONTROL_PATHS=frozenset({
    '.github/workflows/apple-tvos-release-draft-fixtures.yml',
    '.github/workflows/apple-tvos-store-autonomous.yml',
    'docs/milestones/APPLE_TVOS_362_NO_SEND_RECOVERY.md',
    'packaging/apple/tests/fixture_tv362_upload_order.txt',
    'packaging/apple/tests/test_tvos_362_recovery.py',
    'packaging/apple/tests/test_tvos_release_draft.py',
    'packaging/apple/tvos-release-draft/altool-diagnostic.py',
    'packaging/apple/tvos-release-draft/policy.json',
    'packaging/apple/tvos-release-draft/prior-362-no-send.json',
    'packaging/apple/tvos-release-draft/prior-no-send.py',
    'packaging/apple/tvos-release-draft/proof-build-review.json',
    'packaging/apple/tvos-release-draft/provider.py',
    'packaging/apple/tvos-release-draft/signing.sh',
    'packaging/sync-repository-changelog.py',
    'packaging/tests/test_tvos_proof_no_release.py',
    'release-notes/fragments/install-tvos-store-recovery-363.txt',
    'release-notes/localized-fragments.json',
})

def is_exact_tvos_363_private_recovery(git,before,after):
    # One reviewed control-only recovery of the consumed TV 362 attempt.
    # Never suppress a product release or change an existing release note.
    if not all(re.fullmatch(r'[0-9a-f]{40}',v) for v in (before,after)):return False
    try:
        if set(git('diff','--no-renames','--name-only',before,after).decode().splitlines())!=TVOS_363_RECOVERY_CONTROL_PATHS:return False
        d='packaging/apple/tvos-release-draft/'
        old=json.loads(git('show',before+':'+d+'policy.json'))
        new=json.loads(git('show',after+':'+d+'policy.json'))
        if old.get('candidate',{}).get('build')!='362' or old.get('upload_admitted') is not True:return False
        if new.get('candidate')!={**old['candidate'],'build':'363'}:return False
        receipt=git('show',after+':'+d+'prior-362-no-send.json')
        build=git('show',after+':'+d+'proof-build-review.json')
        expected={**old,'candidate':{**old['candidate'],'build':'363'},'proof_only':True,
                  'upload_admitted':False,'signed_proof':None,'final_privacy_review_sha256':None,
                  'proof_activation_review_sha256':None,'proof_build_review_sha256':hashlib.sha256(build).hexdigest(),
                  'prior_362_no_send_receipt_sha256':hashlib.sha256(receipt).hexdigest()}
        if new!=expected or expected['prior_362_no_send_receipt_sha256']!='5e8c1ee8b000de3c99ac86a2d4acf451dae6b479df6bfbedd6d7d1415a029ce6':return False
        review=json.loads(build)
        if review.get('build')!='363' or review.get('ledger_burns')!=['362'] or review.get('reservation_created') is not False or review.get('provider_upload_allowed') is not False:return False
        workflow=git('show',after+':.github/workflows/apple-tvos-store-autonomous.yml').decode()
        if 'OCF_TVOS_MODE: proof' not in workflow or "APPLE_TVOS_STORE_UPLOAD_ENABLED != 'true'" not in workflow:return False
        if any(x in workflow for x in ('secrets.APPLE_UPLOAD_','altool --upload-app','signing.sh upload','admission.py reserve','contents: write')):return False
        a=json.loads(git('show',before+':release-notes/localized-fragments.json'));b=json.loads(git('show',after+':release-notes/localized-fragments.json'))
        if set(a)!=set(b) or a['schema']!=b['schema']:return False
        a,b=a['fragments'],b['fragments'];key='install-tvos-store-recovery-363.txt'
        if key in a or set(b)!=set(a)|{key} or any(b[k]!=v for k,v in a.items()):return False
        note=git('show',after+':release-notes/fragments/'+key);row=b[key]
        if row['source_sha256']!=hashlib.sha256(note).hexdigest() or row['text']!=note.decode().strip():return False
        if set(row['locales'])!={'es','pt-BR','fr','zh-Hans'} or not all(isinstance(x,str) and x.strip() for x in row['locales'].values()):return False
        return True
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError):return False

TVOS_363_PUBLIC_USAGE_FRAGMENT='install-tvos-store-public-cli-proof-363.txt'
TVOS_363_PUBLIC_USAGE_PATHS=frozenset({
    '.github/workflows/apple-tvos-store-autonomous.yml',
    'packaging/apple/tvos-release-draft/altool-public-usage.py',
    'packaging/apple/tests/test_tvos_public_altool_usage.py',
    'packaging/sync-repository-changelog.py',
    'packaging/tests/test_tvos_proof_no_release.py',
    'release-notes/fragments/'+TVOS_363_PUBLIC_USAGE_FRAGMENT,
    'release-notes/localized-fragments.json',
})
TVOS_363_OLD_HELP_BLOCK=b'      - name: Establish actual pinned altool television platform before signing\n        shell: bash\n        run: |\n          set -euo pipefail\n          umask 077\n          scratch=$(mktemp -d)\n          trap \'rm -rf "$scratch"\' EXIT\n          if xcrun altool --help > "$scratch/altool-help.log" 2>&1; then rc=0; else rc=$?; fi\n          MANPAGER=cat man -P cat altool > "$scratch/altool-man.log" 2>&1 || :\n          python3 packaging/apple/tvos-release-draft/altool-diagnostic.py help "$scratch/altool-help.log" "$scratch/altool-man.log" "$rc"\n'
TVOS_363_PUBLIC_HELP_BLOCK=b'      - name: Capture actual pinned altool public usage before signing\n        shell: bash\n        run: python3 packaging/apple/tvos-release-draft/altool-public-usage.py\n'

def is_exact_tvos_363_public_usage_control(git,before,after):
    # Public capability evidence only, no credential gate change, source
    # payload change, provider send, or ordinary product release suppression.
    if not all(re.fullmatch(r'[0-9a-f]{40}',v) for v in (before,after)):return False
    try:
        paths=set(git('diff','--no-renames','--name-only',before,after).decode().splitlines())
        if paths!=TVOS_363_PUBLIC_USAGE_PATHS:return False
        d='packaging/apple/tvos-release-draft/'
        policy=git('show',before+':'+d+'policy.json')
        if git('show',after+':'+d+'policy.json')!=policy:return False
        p=json.loads(policy)
        if not (p.get('candidate',{}).get('build')=='363' and p.get('proof_only') is True
            and p.get('upload_admitted') is False and p.get('signed_proof') is None
            and p.get('final_privacy_review_sha256') is None and
            p.get('prior_362_no_send_receipt_sha256')=='5e8c1ee8b000de3c99ac86a2d4acf451dae6b479df6bfbedd6d7d1415a029ce6'):return False
        wf='.github/workflows/apple-tvos-store-autonomous.yml'
        old=git('show',before+':'+wf);new=git('show',after+':'+wf)
        if old.count(TVOS_363_OLD_HELP_BLOCK)!=1 or old.replace(TVOS_363_OLD_HELP_BLOCK,TVOS_363_PUBLIC_HELP_BLOCK)!=new:return False
        if b'OCF_TVOS_MODE: proof' not in new or any(x in new for x in (b'secrets.APPLE_UPLOAD_',b'signing.sh upload',b'admission.py reserve',b'contents: write')):return False
        a=json.loads(git('show',before+':release-notes/localized-fragments.json'));b=json.loads(git('show',after+':release-notes/localized-fragments.json'))
        if set(a)!=set(b) or a['schema']!=b['schema']:return False
        a,b=a['fragments'],b['fragments'];key=TVOS_363_PUBLIC_USAGE_FRAGMENT
        if key in a or set(b)!=set(a)|{key} or any(b[k]!=v for k,v in a.items()):return False
        note=git('show',after+':release-notes/fragments/'+key);row=b[key]
        if row['source_sha256']!=hashlib.sha256(note).hexdigest() or row['text']!=note.decode().strip():return False
        if set(row['locales'])!={'es','pt-BR','fr','zh-Hans'} or not all(isinstance(x,str) and x.strip() for x in row['locales'].values()):return False
        return True
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError):return False


TVOS_363_UPLOAD_FRAGMENT='install-tvos-store-upload-363.txt'
TVOS_363_UPLOAD_CONTROL_PATHS=frozenset({
    '.github/workflows/apple-tvos-product-rehearsal.yml',
    '.github/workflows/apple-tvos-release-draft-fixtures.yml',
    '.github/workflows/apple-tvos-protected-candidate-proof.yml',
    '.github/workflows/apple-tvos-store-autonomous.yml',
    'packaging/apple/tvos-release-draft/admission.py',
    'packaging/apple/tvos-release-draft/signing.sh',
    'packaging/apple/tvos-release-draft/prepare-363-upload-activation.py',
    'packaging/apple/tvos-release-draft/policy.json',
    'packaging/apple/tvos-release-draft/activation-review.json',
    'packaging/apple/tvos-release-draft/privacy-review.json',
    'packaging/apple/tvos-release-draft/altool-capability-363.json',
    'packaging/apple/tests/test_tvos_363_upload_activation.py',
    'packaging/apple/tests/test_tvos_362_recovery.py',
    'packaging/apple/tests/test_tvos_public_altool_usage.py',
    'packaging/sync-repository-changelog.py',
    'packaging/tests/test_tvos_proof_no_release.py',
    'release-notes/fragments/'+TVOS_363_UPLOAD_FRAGMENT,
    'release-notes/localized-fragments.json',
})
TVOS_363_SIGNED_CONTROLS=(
    '.github/workflows/apple-tvos-store-autonomous.yml',
    'packaging/apple/tvos-release-draft/signing.sh',
    'packaging/apple/tvos-release-draft/payload.py',
    'packaging/apple/tvos-release-draft/provider.py',
    'packaging/apple/tvos-release-draft/admission.py',
)

def is_exact_tvos_363_store_upload_control(git,before,after):
    # Only the freshly signed 363 proof may activate the existing TV route.
    # Control-only classification does not authorize provider delivery.
    if not all(re.fullmatch(r'[0-9a-f]{40}',v) for v in (before,after)):return False
    try:
        paths=set(git('diff','--no-renames','--name-only',before,after).decode().splitlines())
        if paths!=TVOS_363_UPLOAD_CONTROL_PATHS:return False
        # Historical fixture assertions need immutable prior Git objects.
        # Only fetch depth on the first, credential-free source checkout changes.
        for path in ('.github/workflows/apple-tvos-product-rehearsal.yml',
                     '.github/workflows/apple-tvos-release-draft-fixtures.yml',
                     '.github/workflows/apple-tvos-protected-candidate-proof.yml'):
            old=git('show',before+':'+path)
            marker=b'          persist-credentials: false\n'
            if marker not in old or old.replace(marker,b'          fetch-depth: 0\n'+marker,1)!=git('show',after+':'+path):return False
        d='packaging/apple/tvos-release-draft/'
        old=json.loads(git('show',before+':'+d+'policy.json'))
        new=json.loads(git('show',after+':'+d+'policy.json'))
        if old.get('candidate',{}).get('build')!='363' or old.get('proof_only') is not True or old.get('upload_admitted') is not False or old.get('signed_proof') is not None:return False
        if old.get('final_privacy_review_sha256') is not None or old.get('proof_activation_review_sha256') is not None:return False
        if old.get('prior_362_no_send_receipt_sha256')!='5e8c1ee8b000de3c99ac86a2d4acf451dae6b479df6bfbedd6d7d1415a029ce6':return False
        proof=new['signed_proof'];c=old['candidate']
        if set(proof)!={'source','workflow','run','job','build','artifact','artifact_sha256','receipt_sha256'} or not (
            proof['workflow']==before and proof['source']==c['source'] and proof['build']=='363'
            and all(type(proof[k]) is int and proof[k]>0 for k in ('run','job','artifact'))
            and all(re.fullmatch(r'[0-9a-f]{64}',proof[k]) for k in ('artifact_sha256','receipt_sha256'))):return False
        raw_review=git('show',after+':'+d+'activation-review.json');raw_privacy=git('show',after+':'+d+'privacy-review.json')
        raw_cap=git('show',after+':'+d+'altool-capability-363.json')
        expected={**old,'proof_only':False,'upload_admitted':True,'signed_proof':proof,
            'proof_activation_review_sha256':hashlib.sha256(raw_review).hexdigest(),
            'final_privacy_review_sha256':hashlib.sha256(raw_privacy).hexdigest(),
            'altool_capability_review_sha256':hashlib.sha256(raw_cap).hexdigest()}
        if new!=expected:return False
        review=json.loads(raw_review)
        frozen={'status':'REVIEWED_UPLOAD_ONLY_ACTIVATION','source':c['source'],'proof_workflow':before,
            'proof_run':proof['run'],'proof_job':proof['job'],'build':'363',
            'before':{k:hashlib.sha256(git('show',before+':'+k)).hexdigest() for k in TVOS_363_SIGNED_CONTROLS},
            'after':{k:hashlib.sha256(git('show',after+':'+k)).hexdigest() for k in TVOS_363_SIGNED_CONTROLS}}
        if review!=frozen:return False
        workflow=TVOS_363_SIGNED_CONTROLS[0]
        original=git('show',before+':'+workflow)
        if b'OCF_TVOS_MODE: proof' not in original or b'signing.sh upload' in original or b'secrets.APPLE_UPLOAD_' in original:return False
        if git('show',after+':'+workflow)!=git('show',after+':'+d+'apple-tvos-store-autonomous.yml.in'):return False
        for k in TVOS_363_SIGNED_CONTROLS[2:4]:
            if frozen['before'][k]!=frozen['after'][k]:return False
        signed=TVOS_363_SIGNED_CONTROLS[1]
        prior_script=git('show',before+':'+signed);modern_script=git('show',after+':'+signed)
        mark=b'\n  upload)\n';end=b'\n  cleanup)\n'
        for script in (prior_script,modern_script):
            if script.count(mark)!=1 or script.count(end)!=1:return False
        p1,rest=prior_script.split(mark);_,p2=rest.split(end)
        n1,rest=modern_script.split(mark);upload,n2=rest.split(end)
        if (p1,p2)!=(n1,n2):return False
        if not all(x in upload for x in (b'--platform appletvos',b'--api-key',b'--api-issuer',b'--validate-app "$state/verified.ipa"',b'--upload-app -f "$state/verified.ipa"',b'--apple-id 6852250373',b'--bundle-id org.ocfproject.ocf',b'--output-format json')):return False
        if b'--type ' in upload or upload.count(b'xcrun altool --validate-app')!=1 or upload.count(b'xcrun altool --upload-app')!=1:return False
        if not upload.index(b'xcrun altool --validate-app')<upload.index(b'reserved; verify_hash')<upload.index(b'xcrun altool --upload-app'):return False
        cap=json.loads(raw_cap);expected_cap={'schema':2,'build':'363','source':c['source'],'workflow':before,'run':proof['run'],'job':proof['job'],'evidence_access':'INDEPENDENT_AUTHORIZED_REVIEWED_LOG'}
        if set(cap)!=set(expected_cap)|{'raw_job_log_sha256','raw_job_log_bytes','witness'} or any(cap.get(k)!=v for k,v in expected_cap.items()) or not re.fullmatch(r'[0-9a-f]{64}',cap['raw_job_log_sha256']) or type(cap['raw_job_log_bytes']) is not int or not 0<cap['raw_job_log_bytes']<4_000_000:return False
        w=cap['witness'];fixed={'xcode_version':'26.5','xcode_build':'17F42','altool_version':'26.40.1 (174001)','platform_flag':'--platform','platform':'appletvos','validate_form':'--validate-app <file>','upload_form':'--upload-app -f <file>','api_key_flag':'--api-key','api_issuer_flag':'--api-issuer','output_format':'json','identity_flags':['--apple-id','--bundle-id','--bundle-version','--bundle-short-version-string'],'provider_public_id':'NOT_REQUIRED_FOR_JWT'}
        if set(w)!=set(fixed)|{'probes'} or any(w.get(k)!=v for k,v in fixed.items()):return False
        probes=w['probes'];names=['xcode-version','altool-path','general-help','validate-help','upload-help','installed-man','xcode-man']
        if not isinstance(probes,list) or [x.get('probe') for x in probes]!=names or not all(set(x)=={'probe','exit_code','bytes','sha256','timed_out','truncated'} and type(x['exit_code']) is int and x['exit_code']==(1 if x['probe'] in ('validate-help','upload-help') else 0) and type(x['bytes']) is int and 0<x['bytes']<131072 and re.fullmatch(r'[0-9a-f]{64}',x['sha256']) and x['timed_out'] is False and x['truncated'] is False for x in probes):return False
        privacy=json.loads(raw_privacy)
        expected_priv={'status':'APPROVED','app':old['app_record'],'platform':'TV_OS','version':'1.0','version_record':old['version_record_id'],
            'source':c['source'],'build':'363','signed_proof_run':proof['run'],'signed_proof_job':proof['job'],
            'signed_proof_receipt_sha256':proof['receipt_sha256'],'signed_payload_verified':True,'provider_disclosure_submission_authorized':False,
            'privacy_manifest_sha256':hashlib.sha256(git('show',c['source']+':tvos/distribution/PrivacyInfo.xcprivacy')).hexdigest()}
        if any(privacy.get(k)!=v for k,v in expected_priv.items()):return False
        a=json.loads(git('show',before+':release-notes/localized-fragments.json'));b=json.loads(git('show',after+':release-notes/localized-fragments.json'))
        if set(a)!=set(b) or a['schema']!=b['schema']:return False
        a,b=a['fragments'],b['fragments'];key=TVOS_363_UPLOAD_FRAGMENT
        if key in a or set(b)!=set(a)|{key} or any(b[k]!=v for k,v in a.items()):return False
        note=git('show',after+':release-notes/fragments/'+key);row=b[key]
        if row['source_sha256']!=hashlib.sha256(note).hexdigest() or row['text']!=note.decode().strip():return False
        if set(row['locales'])!={'es','pt-BR','fr','zh-Hans'} or not all(isinstance(x,str) and x.strip() for x in row['locales'].values()):return False
        return True
    except (ValueError,KeyError,TypeError,AttributeError,OSError,subprocess.CalledProcessError):return False


TVOS_364_UPLOAD_FRAGMENT='install-tvos-store-upload-364.txt'
TVOS_364_UPLOAD_CONTROL_PATHS=frozenset({
    '.github/workflows/apple-tvos-store-autonomous.yml',
    'packaging/apple/tvos-release-draft/admission.py',
    'packaging/apple/tvos-release-draft/prepare-364-upload-activation.py',
    'packaging/apple/tvos-release-draft/policy.json',
    'packaging/apple/tvos-release-draft/activation-review.json',
    'packaging/apple/tvos-release-draft/privacy-review.json',
    'packaging/apple/tvos-release-draft/altool-capability-364.json',
    'packaging/apple/tests/test_tvos_364_upload_activation.py',
    'packaging/tests/test_tvos_proof_no_release.py',
    'packaging/sync-repository-changelog.py',
    'release-notes/fragments/'+TVOS_364_UPLOAD_FRAGMENT,
    'release-notes/localized-fragments.json',
})

def is_exact_tvos_364_store_upload_control(git,before,after):
    # Only the freshly signed 364 proof may activate the existing TV route.
    # Control-only classification does not authorize provider delivery.
    if not all(re.fullmatch(r'[0-9a-f]{40}',v) for v in (before,after)):return False
    try:
        paths=set(git('diff','--no-renames','--name-only',before,after).decode().splitlines())
        if paths!=TVOS_364_UPLOAD_CONTROL_PATHS:return False
        d='packaging/apple/tvos-release-draft/'
        old=json.loads(git('show',before+':'+d+'policy.json'))
        new=json.loads(git('show',after+':'+d+'policy.json'))
        if old.get('candidate',{}).get('build')!='364' or old.get('proof_only') is not True or old.get('upload_admitted') is not False or old.get('signed_proof') is not None:return False
        if old.get('final_privacy_review_sha256') is not None or old.get('proof_activation_review_sha256') is not None:return False
        if old.get('prior_363_no_send_receipt_sha256')!='78d7b63588549db6fa2ae498f312cf69902e86045b1a493628f4df03b6ebdaf6':return False
        proof=new['signed_proof'];c=old['candidate']
        if set(proof)!={'source','workflow','run','job','build','artifact','artifact_sha256','receipt_sha256'} or not (
            proof['workflow']==before and proof['source']==c['source'] and proof['build']=='364'
            and all(type(proof[k]) is int and proof[k]>0 for k in ('run','job','artifact'))
            and all(re.fullmatch(r'[0-9a-f]{64}',proof[k]) for k in ('artifact_sha256','receipt_sha256'))):return False
        raw_review=git('show',after+':'+d+'activation-review.json');raw_privacy=git('show',after+':'+d+'privacy-review.json')
        raw_cap=git('show',after+':'+d+'altool-capability-364.json')
        expected={**old,'proof_only':False,'upload_admitted':True,'signed_proof':proof,
            'proof_activation_review_sha256':hashlib.sha256(raw_review).hexdigest(),
            'final_privacy_review_sha256':hashlib.sha256(raw_privacy).hexdigest(),
            'altool_capability_review_sha256':hashlib.sha256(raw_cap).hexdigest()}
        if new!=expected:return False
        review=json.loads(raw_review)
        frozen={'status':'REVIEWED_UPLOAD_ONLY_ACTIVATION','source':c['source'],'proof_workflow':before,
            'proof_run':proof['run'],'proof_job':proof['job'],'build':'364',
            'before':{k:hashlib.sha256(git('show',before+':'+k)).hexdigest() for k in TVOS_363_SIGNED_CONTROLS},
            'after':{k:hashlib.sha256(git('show',after+':'+k)).hexdigest() for k in TVOS_363_SIGNED_CONTROLS}}
        if review!=frozen:return False
        workflow=TVOS_363_SIGNED_CONTROLS[0]
        original=git('show',before+':'+workflow)
        if b'OCF_TVOS_MODE: proof' not in original or b'signing.sh upload' in original or b'secrets.APPLE_UPLOAD_' in original:return False
        if git('show',after+':'+workflow)!=git('show',after+':'+d+'apple-tvos-store-autonomous.yml.in'):return False
        for k in TVOS_363_SIGNED_CONTROLS[2:4]:
            if frozen['before'][k]!=frozen['after'][k]:return False
        signed=TVOS_363_SIGNED_CONTROLS[1]
        prior_script=git('show',before+':'+signed);modern_script=git('show',after+':'+signed)
        mark=b'\n  upload)\n';end=b'\n  cleanup)\n'
        for script in (prior_script,modern_script):
            if script.count(mark)!=1 or script.count(end)!=1:return False
        p1,rest=prior_script.split(mark);_,p2=rest.split(end)
        n1,rest=modern_script.split(mark);upload,n2=rest.split(end)
        if (p1,p2)!=(n1,n2):return False
        if not all(x in upload for x in (b'--platform appletvos',b'--api-key',b'--api-issuer',b'--validate-app "$state/verified.ipa"',b'--upload-app -f "$state/verified.ipa"',b'--apple-id 6852250373',b'--bundle-id org.ocfproject.ocf',b'--output-format json')):return False
        if b'--type ' in upload or upload.count(b'xcrun altool --validate-app')!=1 or upload.count(b'xcrun altool --upload-app')!=1:return False
        if not upload.index(b'xcrun altool --validate-app')<upload.index(b'reserved; verify_hash')<upload.index(b'xcrun altool --upload-app'):return False
        cap=json.loads(raw_cap);expected_cap={'schema':2,'build':'364','source':c['source'],'workflow':before,'run':proof['run'],'job':proof['job'],'evidence_access':'INDEPENDENT_AUTHORIZED_REVIEWED_LOG'}
        if set(cap)!=set(expected_cap)|{'raw_job_log_sha256','raw_job_log_bytes','witness'} or any(cap.get(k)!=v for k,v in expected_cap.items()) or not re.fullmatch(r'[0-9a-f]{64}',cap['raw_job_log_sha256']) or type(cap['raw_job_log_bytes']) is not int or not 0<cap['raw_job_log_bytes']<4_000_000:return False
        w=cap['witness'];fixed={'xcode_version':'26.5','xcode_build':'17F42','altool_version':'26.40.1 (174001)','platform_flag':'--platform','platform':'appletvos','validate_form':'--validate-app <file>','upload_form':'--upload-app -f <file>','api_key_flag':'--api-key','api_issuer_flag':'--api-issuer','output_format':'json','identity_flags':['--apple-id','--bundle-id','--bundle-version','--bundle-short-version-string'],'provider_public_id':'NOT_REQUIRED_FOR_JWT'}
        if set(w)!=set(fixed)|{'probes'} or any(w.get(k)!=v for k,v in fixed.items()):return False
        probes=w['probes'];names=['xcode-version','altool-path','general-help','validate-help','upload-help','installed-man','xcode-man']
        if not isinstance(probes,list) or [x.get('probe') for x in probes]!=names or not all(set(x)=={'probe','exit_code','bytes','sha256','timed_out','truncated'} and type(x['exit_code']) is int and x['exit_code']==(1 if x['probe'] in ('validate-help','upload-help') else 0) and type(x['bytes']) is int and 0<x['bytes']<131072 and re.fullmatch(r'[0-9a-f]{64}',x['sha256']) and x['timed_out'] is False and x['truncated'] is False for x in probes):return False
        privacy=json.loads(raw_privacy)
        expected_priv={'status':'APPROVED','app':old['app_record'],'platform':'TV_OS','version':'1.0','version_record':old['version_record_id'],
            'source':c['source'],'build':'364','signed_proof_run':proof['run'],'signed_proof_job':proof['job'],
            'signed_proof_receipt_sha256':proof['receipt_sha256'],'signed_payload_verified':True,'provider_disclosure_submission_authorized':False,
            'privacy_manifest_sha256':hashlib.sha256(git('show',c['source']+':tvos/distribution/PrivacyInfo.xcprivacy')).hexdigest()}
        if any(privacy.get(k)!=v for k,v in expected_priv.items()):return False
        a=json.loads(git('show',before+':release-notes/localized-fragments.json'));b=json.loads(git('show',after+':release-notes/localized-fragments.json'))
        if set(a)!=set(b) or a['schema']!=b['schema']:return False
        a,b=a['fragments'],b['fragments'];key=TVOS_364_UPLOAD_FRAGMENT
        if key in a or set(b)!=set(a)|{key} or any(b[k]!=v for k,v in a.items()):return False
        note=git('show',after+':release-notes/fragments/'+key);row=b[key]
        if row['source_sha256']!=hashlib.sha256(note).hexdigest() or row['text']!=note.decode().strip():return False
        if set(row['locales'])!={'es','pt-BR','fr','zh-Hans'} or not all(isinstance(x,str) and x.strip() for x in row['locales'].values()):return False
        return True
    except (ValueError,KeyError,TypeError,AttributeError,OSError,subprocess.CalledProcessError):return False


TVOS_363_PREFLIGHT_AUTH_FRAGMENT='install-tvos-store-preflight-auth-363.txt'
TVOS_363_PREFLIGHT_AUTH_PATHS=frozenset({
    '.github/workflows/apple-tvos-store-autonomous.yml',
    'packaging/apple/tvos-release-draft/apple-tvos-store-autonomous.yml.in',
    'packaging/apple/tvos-release-draft/activation-review.json',
    'packaging/apple/tvos-release-draft/policy.json',
    'packaging/apple/tests/test_tvos_release_draft.py',
    'packaging/sync-repository-changelog.py',
    'packaging/tests/test_tvos_proof_no_release.py',
    'release-notes/fragments/'+TVOS_363_PREFLIGHT_AUTH_FRAGMENT,
    'release-notes/localized-fragments.json',
})
TVOS_363_PREFLIGHT_OLD_ENV=b'      - name: Authoritative TV provider GET history, never infer absence from denial\n        env:\n'
TVOS_363_PREFLIGHT_NEW_ENV=b'      - name: Authoritative TV provider GET history, never infer absence from denial\n        env:\n          GH_TOKEN: ${{ github.token }}\n'

def is_exact_tvos_363_preflight_auth_control(git,before,after):
    # Only restore GitHub CLI authentication to the existing read-only
    # metadata/provider preflight. No signer, provider, scope or product change.
    if not all(re.fullmatch(r'[0-9a-f]{40}',v) for v in (before,after)):return False
    try:
        paths=set(git('diff','--no-renames','--name-only',before,after).decode().splitlines())
        if paths!=TVOS_363_PREFLIGHT_AUTH_PATHS:return False
        d='packaging/apple/tvos-release-draft/';workflow='.github/workflows/apple-tvos-store-autonomous.yml'
        old=git('show',before+':'+workflow);new=git('show',after+':'+workflow)
        if old.count(TVOS_363_PREFLIGHT_OLD_ENV)!=1 or TVOS_363_PREFLIGHT_NEW_ENV in old or old.replace(TVOS_363_PREFLIGHT_OLD_ENV,TVOS_363_PREFLIGHT_NEW_ENV)!=new:return False
        template=d+'apple-tvos-store-autonomous.yml.in'
        if git('show',before+':'+template)!=old or git('show',after+':'+template)!=new:return False
        oldp=json.loads(git('show',before+':'+d+'policy.json'));newp=json.loads(git('show',after+':'+d+'policy.json'))
        if not (oldp.get('candidate',{}).get('build')=='363' and oldp.get('proof_only') is False and oldp.get('upload_admitted') is True
                and oldp.get('prior_362_no_send_receipt_sha256')=='5e8c1ee8b000de3c99ac86a2d4acf451dae6b479df6bfbedd6d7d1415a029ce6'):return False
        raw_old=git('show',before+':'+d+'activation-review.json');raw_new=git('show',after+':'+d+'activation-review.json')
        if oldp.get('proof_activation_review_sha256')!=hashlib.sha256(raw_old).hexdigest():return False
        if newp!={**oldp,'proof_activation_review_sha256':hashlib.sha256(raw_new).hexdigest()}:return False
        oldr=json.loads(raw_old);newr=json.loads(raw_new)
        if oldr['after'].get(workflow)!=hashlib.sha256(old).hexdigest():return False
        if newr!={**oldr,'after':{**oldr['after'],workflow:hashlib.sha256(new).hexdigest()}}:return False
        a=json.loads(git('show',before+':release-notes/localized-fragments.json'));b=json.loads(git('show',after+':release-notes/localized-fragments.json'))
        if set(a)!=set(b) or a['schema']!=b['schema']:return False
        a,b=a['fragments'],b['fragments'];key=TVOS_363_PREFLIGHT_AUTH_FRAGMENT
        if key in a or set(b)!=set(a)|{key} or any(b[k]!=v for k,v in a.items()):return False
        note=git('show',after+':release-notes/fragments/'+key);row=b[key]
        if row['source_sha256']!=hashlib.sha256(note).hexdigest() or row['text']!=note.decode().strip():return False
        if set(row['locales'])!={'es','pt-BR','fr','zh-Hans'} or not all(isinstance(x,str) and x.strip() for x in row['locales'].values()):return False
        return True
    except (ValueError,KeyError,TypeError,AttributeError,OSError,subprocess.CalledProcessError):return False



TVOS_364_RECOVERY_FRAGMENT='install-tvos-store-recovery-364.txt'
TVOS_364_RECOVERY_PATHS=frozenset({
    '.github/workflows/apple-tvos-store-autonomous.yml',
    'packaging/apple/tests/test_tvos_363_upload_activation.py',
    'packaging/apple/tvos-release-draft/admission.py',
    'packaging/apple/tvos-release-draft/policy.json',
    'packaging/apple/tvos-release-draft/proof-build-review.json',
    'packaging/apple/tvos-release-draft/provider.py',
    'packaging/apple/tvos-release-draft/signing.sh',
    'packaging/apple/tvos-release-draft/prior-363-no-send.json',
    'packaging/apple/tvos-release-draft/prior-363-no-send.py',
    'packaging/sync-repository-changelog.py',
    'packaging/tests/test_tvos_proof_no_release.py',
    'release-notes/fragments/'+TVOS_364_RECOVERY_FRAGMENT,
    'release-notes/localized-fragments.json',
})

def is_exact_tvos_364_private_recovery(git,before,after):
    """One exact control-only recovery of the consumed TV 363 attempt."""
    if not all(re.fullmatch(r'[0-9a-f]{40}',v) for v in (before,after)):return False
    try:
        if set(git('diff','--no-renames','--name-only',before,after).decode().splitlines())!=TVOS_364_RECOVERY_PATHS:return False
        d='packaging/apple/tvos-release-draft/'; old=json.loads(git('show',before+':'+d+'policy.json')); new=json.loads(git('show',after+':'+d+'policy.json'))
        if old.get('candidate',{}).get('build')!='363' or old.get('upload_admitted') is not True:return False
        receipt=git('show',after+':'+d+'prior-363-no-send.json'); build=git('show',after+':'+d+'proof-build-review.json')
        expected={**old,'candidate':{**old['candidate'],'build':'364'},'proof_only':True,'upload_admitted':False,'signed_proof':None,'final_privacy_review_sha256':None,'proof_activation_review_sha256':None,'proof_build_review_sha256':hashlib.sha256(build).hexdigest(),'prior_363_no_send_receipt_sha256':hashlib.sha256(receipt).hexdigest()}
        expected.pop('altool_capability_review_sha256',None)
        if new!=expected or expected['prior_363_no_send_receipt_sha256']!='78d7b63588549db6fa2ae498f312cf69902e86045b1a493628f4df03b6ebdaf6':return False
        review=json.loads(build)
        if review.get('build')!='364' or review.get('ledger_burns')!=['362','363'] or review.get('provider_history_observation')!='DEFERRED_TO_EXACT_UPLOAD_PREFLIGHT' or review.get('processed_builds') is not None or review.get('pending_uploads') is not None or review.get('reservation_created') is not False or review.get('provider_upload_allowed') is not False:return False
        workflow=git('show',after+':.github/workflows/apple-tvos-store-autonomous.yml')
        if workflow!=git('show','9fe950f38b6678f9e2485a61020bd9cbfc919a3f:.github/workflows/apple-tvos-store-autonomous.yml'):return False
        a=json.loads(git('show',before+':release-notes/localized-fragments.json'));b=json.loads(git('show',after+':release-notes/localized-fragments.json'))
        if set(a)!=set(b) or a['schema']!=b['schema']:return False
        a,b=a['fragments'],b['fragments'];key=TVOS_364_RECOVERY_FRAGMENT
        if key in a or set(b)!=set(a)|{key} or any(b[k]!=v for k,v in a.items()):return False
        note=git('show',after+':release-notes/fragments/'+key);row=b[key]
        return row['source_sha256']==hashlib.sha256(note).hexdigest() and row['text']==note.decode().strip() and set(row['locales'])=={'es','pt-BR','fr','zh-Hans'} and all(isinstance(x,str) and x.strip() for x in row['locales'].values())
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError):return False

PUBLIC_STORE_CONTROL_PATHS=frozenset({
    '.github/workflows/apple-autonomous-unsigned-rehearsal.yml',
    '.github/workflows/apple-mac-app-store-native-rehearsal-v2.yml',
    '.github/workflows/apple-mac-app-store.yml',
    '.github/workflows/apple-testflight.yml',
    'docs/milestones/APPLE_PRODUCTION_PREPARATION.md',
    'docs/milestones/APPLE_STORE_AUTOMATIC_DELIVERY_PLAN.md',
    'docs/milestones/ORDINARY_STORE_DELIVERY_CATCHUP.md',
    'packaging/apple/autonomous-qa-native-receipt.py',
    'packaging/apple/mac-app-store-native-rehearsal-v2.sh',
    'packaging/apple/mac-app-store-release.py',
    'packaging/apple/mac-app-store-signing-core-v2.sh',
    'packaging/apple/mac-app-store-signing.sh',
    'packaging/apple/public-store-altool-result.py',
    'packaging/apple/public-store-build-asc.py',
    'packaging/apple/public-store-delivery-plan.py',
    'packaging/apple/public-store-delivery-queue.py',
    'packaging/apple/public-store-delivery-standing-policy.json',
    'packaging/apple/public-store-source-admission.py',
    'packaging/apple/public-store-stage.sh',
    'packaging/apple/public-store-upload-policy.json',
    'packaging/apple/public-store-upload-reservation.py',
    'packaging/apple/release.py',
    'packaging/apple/signing.sh',
    'packaging/apple/tests/test_autonomous_qa_native_receipt.py',
    'packaging/apple/tests/test_mac_app_store_release.py',
    'packaging/apple/tests/test_mac_store_payload_permissions.py',
    'packaging/apple/tests/test_mac_store_signed_only_proof.py',
    'packaging/apple/tests/test_public_store_altool_result.py',
    'packaging/apple/tests/test_public_store_build_asc.py',
    'packaging/apple/tests/test_public_store_delivery_plan.py',
    'packaging/apple/tests/test_public_store_delivery_queue.py',
    'packaging/apple/tests/test_public_store_source_admission.py',
    'packaging/apple/tests/test_public_store_upload_reservation.py',
    'packaging/apple/tests/test_release.py',
    'packaging/apple/workflow-templates/apple-store-delivery-queue.yml.template',
    'packaging/ordinary-store-delivery-seams.py',
    'packaging/play/recovery-scope-policy.json',
    'packaging/play/recovery_scope.py',
    'packaging/play/test_recovery_scope.py',
    'packaging/sync-repository-changelog.py',
    'packaging/tests/test_ordinary_store_delivery_seams.py',
    'packaging/tests/test_public_store_control_no_release.py',
    'release-notes/fragments/install-apple-public-store-source-control.txt',
    'release-notes/localized-fragments.json',
})

def is_exact_public_store_source_control(git,before,after):
    """A dormant exact Store control-only preparation is not a product release."""
    if not all(re.fullmatch(r'[0-9a-f]{40}',v) for v in (before,after)):return False
    try:
        if set(git('diff','--no-renames','--name-only',before,after).decode().splitlines())!=PUBLIC_STORE_CONTROL_PATHS:return False
        for filename in ('public-store-upload-policy.json','public-store-delivery-standing-policy.json'):
            policy=json.loads(git('show',after+':packaging/apple/'+filename))
            if set(policy['platforms'])!={'IOS','MAC_OS'} or any(v.get('admitted') is not False or v.get('exclusive_uploader') is not False for v in policy['platforms'].values()):return False
        old=json.loads(git('show',before+':release-notes/localized-fragments.json'));new=json.loads(git('show',after+':release-notes/localized-fragments.json'))
        if set(old)!=set(new) or old['schema']!=new['schema']:return False
        a,b=old['fragments'],new['fragments'];key='install-apple-public-store-source-control.txt'
        if key in a or set(b)!=set(a)|{key} or any(b[k]!=v for k,v in a.items()):return False
        note=git('show',after+':release-notes/fragments/'+key);row=b[key]
        return row['source_sha256']==hashlib.sha256(note).hexdigest() and row['text']==note.decode().strip() and set(row['locales'])=={'es','pt-BR','fr','zh-Hans'} and all(isinstance(x,str) and x.strip() for x in row['locales'].values())
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError):return False


PUBLIC_STORE_FROZEN_PREPARE_PATHS=frozenset({
    '.github/workflows/apple-autonomous-unsigned-rehearsal.yml',
    '.github/workflows/apple-testflight.yml',
    'packaging/apple/mac-app-store-native-rehearsal-v2.sh',
    'packaging/apple/mac-app-store-signing-core-v2.sh',
    'packaging/apple/public-store-source-admission.py',
    'packaging/sync-repository-changelog.py',
    'packaging/tests/test_public_store_control_no_release.py',
    'release-notes/fragments/fix-apple-frozen-production-prepare.txt',
    'release-notes/localized-fragments.json',
})

def is_exact_public_store_frozen_prepare_fix(git,before,after):
    """Only the exact frozen product preparation correction; no product tag."""
    if before!='3396537b73d29ed5ca316f9b4a8455abf7d85d9a' or not re.fullmatch(r'[0-9a-f]{40}',after):return False
    try:
        if set(git('diff','--no-renames','--name-only',before,after).decode().splitlines())!=PUBLIC_STORE_FROZEN_PREPARE_PATHS:return False
        for path in PUBLIC_STORE_FROZEN_PREPARE_PATHS:
            if path.endswith(('.yml','.sh')):
                old=git('show',before+':'+path);new=git('show',after+':'+path)
                if old.count(b' --native-marketing-version 1.0')!=1 or new!=old.replace(b' --native-marketing-version 1.0',b''):return False
        old=json.loads(git('show',before+':release-notes/localized-fragments.json'));new=json.loads(git('show',after+':release-notes/localized-fragments.json'))
        if set(old)!=set(new) or old['schema']!=new['schema']:return False
        a,b=old['fragments'],new['fragments'];key='fix-apple-frozen-production-prepare.txt'
        if key in a or set(b)!=set(a)|{key} or any(b[k]!=v for k,v in a.items()):return False
        note=git('show',after+':release-notes/fragments/'+key);row=b[key]
        return row['source_sha256']==hashlib.sha256(note).hexdigest() and row['text']==note.decode().strip() and set(row['locales'])=={'es','pt-BR','fr','zh-Hans'} and all(isinstance(x,str) and x.strip() for x in row['locales'].values())
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError):return False


PUBLIC_STORE_EXACT_MARKETING_PATHS=frozenset({
    '.github/workflows/apple-autonomous-unsigned-rehearsal.yml',
    '.github/workflows/apple-testflight.yml',
    'packaging/apple/mac-app-store-native-rehearsal-v2.sh',
    'packaging/apple/mac-app-store-signing-core-v2.sh',
    'packaging/apple/public-store-native-marketing.py',
    'packaging/apple/public-store-source-admission.py',
    'packaging/sync-repository-changelog.py',
    'packaging/tests/test_public_store_control_no_release.py',
    'release-notes/fragments/fix-apple-exact-native-marketing-version.txt',
    'release-notes/localized-fragments.json',
})

def is_exact_public_store_marketing_fix(git,before,after):
    if before!='f5b74a47d9136634ce37573781a494f11aa7258d' or not re.fullmatch(r'[0-9a-f]{40}',after):return False
    try:
        if set(git('diff','--no-renames','--name-only',before,after).decode().splitlines())!=PUBLIC_STORE_EXACT_MARKETING_PATHS:return False
        for path in PUBLIC_STORE_EXACT_MARKETING_PATHS:
            if path.endswith(('.yml','.sh')):
                old=git('show',before+':'+path);new=git('show',after+':'+path)
                lines=[line for line in new.splitlines(keepends=True) if b'public-store-native-marketing.py' in line]
                if len(lines)!=1 or new.replace(lines[0],b'',1)!=old:return False
        old=json.loads(git('show',before+':release-notes/localized-fragments.json'));new=json.loads(git('show',after+':release-notes/localized-fragments.json'))
        if set(old)!=set(new) or old['schema']!=new['schema']:return False
        a,b=old['fragments'],new['fragments'];key='fix-apple-exact-native-marketing-version.txt'
        if key in a or set(b)!=set(a)|{key} or any(b[k]!=v for k,v in a.items()):return False
        note=git('show',after+':release-notes/fragments/'+key);row=b[key]
        return row['source_sha256']==hashlib.sha256(note).hexdigest() and row['text']==note.decode().strip() and set(row['locales'])=={'es','pt-BR','fr','zh-Hans'} and all(isinstance(x,str) and x.strip() for x in row['locales'].values())
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError):return False

# Exact owner-approved Store control, never a fresh public product release.
PUBLIC_STORE_DIRECT_DELIVERY_CONTENT = {'.github/workflows/apple-testflight.yml': '40bd4e4f4791c3cfee4acf0bf8a7646a276f979c1ef84bbb7dcfcb81f3e82769', '.github/workflows/apple-mac-app-store.yml': 'be4f00c4c1195ba9fb38eb35cae105c44dcefda3583ccf617cfa807d6f621109', 'packaging/apple/public-store-source-admission.py': '64b142c6b261f2375b87ce078aa8c81e2f0f14cfbd1741fdeddf3d5f3d32efec', 'packaging/apple/public-store-delivery-admission.py': 'b26aaba43adddae52772a81440211898ad39f6afb3568dd85f77bdfdabdb9924', 'packaging/apple/public-store-upload-policy.json': '90709c7f303b4062cfbfacf4d7df81638e116724e071404d3cf40d1a90cb00bf', 'packaging/apple/signing.sh': 'e2199a88c046d55fcd13e456474a327390e08c5581b4b96ffa7a7ff56029d572', 'packaging/apple/mac-app-store-signing.sh': 'b483da0832569d8b31cc28bc2c8a6716eb09004b992771c5800fdc9cb2ab5a7a', 'packaging/apple/tests/test_public_store_delivery_admission.py': 'bd50b0492dd408cff1d869c3366ecef06726dc8eca7d72907d83cd0f8914bcac', 'packaging/apple/tests/test_public_store_source_admission.py': '9a1e93b628fb4cb127a47a36e37d4b68ce1d3f6ea6f2384a39efdf51957f3a8c', 'packaging/apple/tests/test_mac_app_store_release.py': 'd597bfc55df2a4bcc382689252e06b31600bc724dfcd522211a8bc365bb0b74d', 'packaging/apple/tests/test_mac_store_signed_only_proof.py': '3929831c77cefc8f639958994677a8378453c43b7feaf7917315437f6f488392', 'packaging/tests/test_public_store_control_no_release.py': 'a8301586bb77215c9190a28b256b6f42362a02aacc05dffe9f09b9f7347f43a9', 'docs/milestones/APPLE_PRODUCTION_PREPARATION.md': 'b3e2b7bbb6ca08180863430e18d3de8414c56ab1512bef19f127c9eeae59c1bd', 'release-notes/fragments/fix-apple-direct-store-delivery.txt': '2d65425d09d191c2329643b9b41c456c867e8950456e769c2d2bf01bf255a450', 'release-notes/localized-fragments.json': 'cbe87400fe68e1d57e7d570f13b982f305983292926304ef4c8a75f2155d46b7'}
PUBLIC_STORE_DIRECT_DELIVERY_PATHS=frozenset(PUBLIC_STORE_DIRECT_DELIVERY_CONTENT)|{'packaging/sync-repository-changelog.py'}

def is_exact_public_store_direct_delivery(git,before,after):
    if before!='140181ea92646c68be09ae7e5a1db38ce5c944f8' or not re.fullmatch(r'[0-9a-f]{40}',after):return False
    try:
        if set(git('diff','--no-renames','--name-only',before,after).decode().splitlines())!=PUBLIC_STORE_DIRECT_DELIVERY_PATHS:return False
        return all(hashlib.sha256(git('show',after+':'+path)).hexdigest()==digest for path,digest in PUBLIC_STORE_DIRECT_DELIVERY_CONTENT.items())
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError):return False

# Exact standing Store delivery control: no new ordinary product release.
PUBLIC_STORE_STANDING_DELIVERY_CONTENT = {'.github/workflows/apple-mac-app-store.yml': 'bd370ff9a53a003af3c958dacfea551ceac06844907e89c53cd3b8a8555cb2fd', '.github/workflows/apple-store-delivery-queue.yml': '7c6a1bcf68d20da92d00ab1159e5fc8b73533f8c4f5c4162a2434739305c978c', '.github/workflows/apple-testflight.yml': '2c3e2e54f02a69d5d802f733f8404d2a733d52763030b9038d729fa3c94ae1ca', '.github/workflows/apple-tvos-store-autonomous.yml': 'a8e4f246d764b34b59b768acd862118e3e040782cedea7b73ddd69f4f82f626c', 'docs/milestones/APPLE_STORE_AUTOMATIC_DELIVERY_PLAN.md': '1aecad5aba9b946e75d535b76da7f0b4b382740c6798a9d5f91aa7569df088a2', 'packaging/apple/mac-app-store-signing.sh': '0c3f078587c49613fed2f4c5a9bb7709ad148e71930df1c479fe2f1aae0881de', 'packaging/apple/public-store-build-asc.py': '24e895852266679ed6b66d5a6adeedc95035004fa866903375d8f87e273ef43d', 'packaging/apple/public-store-delivery-admission.py': '2892654878ea7ff259fb325a3a16f68465ba4f341560a71d3e06fad045a06240', 'packaging/apple/public-store-delivery-plan.py': 'df1107fb4eaaf0ba15e8c36677c0454cf99e1e09e775a84b993840efbbbc1f5c', 'packaging/apple/public-store-delivery-queue.py': 'e57200eeb5cfedaf97eb7652091d782282c454e3831ca4b5f12156e13768f198', 'packaging/apple/public-store-delivery-standing-policy.json': '63291ca0c767d20f88317f2a4ba361cac63b21f16a43b2504c56c33be865f678', 'packaging/apple/public-store-queue-terminal.py': '326cb582ae20250623b6e39d53f63adfec08cb3f52e650098d22b6a6cf480b37', 'packaging/apple/public-store-source-admission.py': '365262edfb7ea9f8c4a923ddf6ada1ac1b19c4e6e4adc8d398146174184f8509', 'packaging/apple/public-store-upload-reservation.py': '085def72272b8aa2089efb922d74ec23f548a85cb411e181acedc776bb79ea4c', 'packaging/apple/signing.sh': '93b51d3f7ccd6ec0b8f2b8b8a04898d4b54ec275e0fc6860865b58536b187014', 'packaging/apple/tests/test_mac_store_signed_only_proof.py': '9df0e647ac463c7a43fc7d8962fba97a8c04d1e297439f1886d1416a2a0a2d35', 'packaging/apple/tests/test_public_store_build_asc.py': 'e7f1e7e2782d6d794f3196337e835b43fb9ba5d3992ef0775dbbc4b803444f0f', 'packaging/apple/tests/test_public_store_delivery_plan.py': '3f140898e434e805b08da10d6bd60674f2a1e2f986b28b3ca70ca17c5efcb41a', 'packaging/apple/tests/test_public_store_delivery_queue.py': 'ee6a3ac36c11ae82bb44024d4ce917501adb35a6ab92a6741fb8565cc85f3a1a', 'packaging/apple/tests/test_public_store_queue_terminal.py': '1f029b42f84256662c95003a8538f086e8a61ee49f14f2dbaabcd3d14a65bb7a', 'packaging/apple/tests/test_public_store_source_admission.py': '05d4bae3667d6fcb881453f3c7d548733945881b79e89e00e2850b026b520c02', 'packaging/apple/tests/test_tvos_release_draft.py': '20627d1fa65ee6972616ab0639c754ca15d29957fea989d5584a1f84c953d441', 'packaging/apple/tvos-release-draft/admission.py': '7da218a63167f1b1070f929ab2bdfcef0d2d5396934dd8b808567ec73b65a78e', 'packaging/apple/tvos-release-draft/apple-tvos-store-autonomous.yml.in': 'a8e4f246d764b34b59b768acd862118e3e040782cedea7b73ddd69f4f82f626c', 'packaging/apple/tvos-release-draft/provider.py': '28008eaff8431911c923952caabcd79f663991c6866477d8a012eec76ac0f222', 'packaging/apple/tvos-release-draft/signing.sh': 'bbbb1440147c6e9b1d4f19748c54391874e38c7a10cf35188502696912527193', 'packaging/apple/workflow-templates/apple-store-delivery-queue.yml.template': '7c6a1bcf68d20da92d00ab1159e5fc8b73533f8c4f5c4162a2434739305c978c', 'packaging/tests/test_public_store_control_no_release.py': 'b9a6732fd2dd308d1dbd8d577c3669067d02c7becbbd2bac25133caffb7bb973', 'release-notes/fragments/fix-apple-standing-store-delivery.txt': 'a5077eebac33d43d8be89282bf3314c92bb8da50540f97de9a0c0df2f223eed3', 'release-notes/localized-fragments.json': 'ec3b9c0c46317ec6544d908b3a598f364091325a0992768c891a8329bb059784'}
PUBLIC_STORE_STANDING_DELIVERY_PATHS=frozenset(PUBLIC_STORE_STANDING_DELIVERY_CONTENT)|{'packaging/sync-repository-changelog.py'}

def is_exact_public_store_standing_delivery(git,before,after):
    if before!='cd79adfe0053270583c212a7db2b1e010875e512' or not re.fullmatch(r'[0-9a-f]{40}',after):return False
    try:
        if set(git('diff','--no-renames','--name-only',before,after).decode().splitlines())!=PUBLIC_STORE_STANDING_DELIVERY_PATHS:return False
        return all(hashlib.sha256(git('show',after+':'+path)).hexdigest()==digest for path,digest in PUBLIC_STORE_STANDING_DELIVERY_CONTENT.items())
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError):return False

# Exact source-only Apple publication-origin and capability hold correction.
PUBLIC_STORE_QUEUE_ORIGIN_FIX_CONTENT = {'.github/workflows/app-release-candidates.yml': '678b38de1013694f34c2910a1ea77a4c43387398d6c6595b1d2d126db02eb712', '.github/workflows/apple-store-delivery-queue.yml': '2230bea96e5ca91eaf5447461b2c600e0af69177471de303694ff499df08b640', 'docs/milestones/APPLE_STORE_AUTOMATIC_DELIVERY_PLAN.md': 'f1ec9f1961eafc869d6d7a853df81a4469a90a96ac433adb897d6443dc421487', 'packaging/apple/public-store-delivery-plan.py': '907ccf42ef98fdbe950bfb61e635ad68384f148c795db373ab497903deb18c11', 'packaging/apple/public-store-delivery-queue.py': '3ec94f86e60b4e8745668f8306b3ca890c75b23eeae966286687b75f7de413b6', 'packaging/apple/public-store-delivery-standing-policy.json': '3dc74f8e6a8a55290b473157f3fc04b10505825377831eb446c99fe6df07bd89', 'packaging/apple/tests/test_public_store_delivery_plan.py': '9d87243ed5324d1d2ee37beaa1039d974844c065954347efccf0364c276d987a', 'packaging/apple/tests/test_public_store_delivery_queue.py': '488d5f61cf4a39640676ed01a23639e9e407afde314988111afff700d4873e07', 'packaging/apple/workflow-templates/apple-store-delivery-queue.yml.template': '2230bea96e5ca91eaf5447461b2c600e0af69177471de303694ff499df08b640', 'packaging/test/test_release_order.py': '4ad55e3a95779befc51564157ab3c56240632fa3eb2d4c78ef224b4ce698129d', 'packaging/tests/test_public_store_control_no_release.py': '0933d33b7a760b0f040811263f0a8baa1bc69c93ed37ea74ed68e0225be4ae2e', 'release-notes/fragments/fix-apple-queue-publication-parity.txt': '68545900e5edafab18e294f94161be8b02d214f88878a9bd58ddef416d04a45f', 'release-notes/localized-fragments.json': '42f41ad9679bb0d4bb20bd8369300a3c6c876248526f016c845dbba7cb8a310c'}
PUBLIC_STORE_QUEUE_ORIGIN_FIX_PATHS=frozenset(PUBLIC_STORE_QUEUE_ORIGIN_FIX_CONTENT)|{'packaging/sync-repository-changelog.py'}

def is_exact_public_store_queue_origin_fix(git,before,after):
    if before!='96ad3c52daab0d46a57e0e66709d0f7b0248b51b' or not re.fullmatch(r'[0-9a-f]{40}',after):return False
    try:
        if set(git('diff','--no-renames','--name-only',before,after).decode().splitlines())!=PUBLIC_STORE_QUEUE_ORIGIN_FIX_PATHS:return False
        return all(hashlib.sha256(git('show',after+':'+path)).hexdigest()==digest for path,digest in PUBLIC_STORE_QUEUE_ORIGIN_FIX_CONTENT.items())
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError):return False



# Exact Play cumulative note-review control. This is not a general packaging
# path exemption. The ordinary candidate, provider admission and product
# policies are untouched; the inactive compound/qualification helpers are not
# routed into production. Freeze the whole reviewed source set and origin.
PLAY_CUMULATIVE_CONTROL_BASE = "a42079fbc6c92a9db13de564ff4b4b5f0543082f"
PLAY_CUMULATIVE_CONTROL_CONTENT = {
    'packaging/play/cumulative_compact.py': '1f5bd06378b595c005b3c37aa3bcbcae975cc845a52eb3b2d90d2dd3e9f9cad5',
    'packaging/play/cumulative_compound.py': 'c332bf81f9705476e5093a901c4f4c98b45aefd10cf419b5ce74e04e7cde2986',
    'packaging/play/cumulative_historical_scope.py': '4d3f121f826b0c699141db7b0967a78d4aef15d9226263a0a2981e73fa879e92',
    'packaging/play/cumulative_notes.py': '2e1cd2106d86fe85a81c5597e6d82ebc145ee7032e88e9e630d6e6d00d37718e',
    'packaging/play/cumulative_qualification_scope.py': '9ef98888035c1dded14b0fc7b9b29c58036d188598fa6781eadfee8a13ea6f99',
    'packaging/play/test_cumulative_compact.py': '63f2fdf7e871b79086e2be536e8d333468faca00d5fc5937faa66f35c090a2db',
    'packaging/play/test_cumulative_compound.py': 'abe53641a379993079bd62835c5475946439164f2cbeef0b92d26f2b9328467d',
    'packaging/play/test_cumulative_historical_scope.py': '222cb1bf78242c831b8956a7db918eecec46f15d700a3feb865bae1b72e270f5',
    'packaging/play/test_cumulative_qualification_scope.py': 'bb0b2a8ede2bd365438f0477539be012e6ec19fa39ed42cdaa89e15231dfc079',
    'packaging/tests/test_play_cumulative_control_no_release.py': '38dee8d7ab635afd28a8efbea35c0c634a61987007c7962624b45143cd6dfe63',
    'release-notes/fragments/fix-play-cumulative-note-review.txt': '5a1e16a8033cafc29c3a7916bbdda7bb493a7ae5354c6ede93c4dfbbe29f748a',
    'release-notes/localized-fragments.json': 'ce18908b7d3c335ed493b7088eeec6863066a5a51bcfded2bcf3aff3ad2addbd',
    'release-notes/play-cumulative-compact/18c3c85527cc7e98f66f95e9ba0138ed5e695db01ea41e9eabe18947921f7ddb.json': '31548be3cec7802f07a46cb425f372ec44780ca8cd5716bccc007dbdda0cfdb4',
    'release-notes/play-cumulative-compact/3630dceb5327afdd600777ae5ffef95348761b022e285d15ebf71155fab29f56.json': '7a92abe7751a9e61fef85b526df1e74c97539a39e650a77c07bec6473ecfc6e3',
    'release-notes/play-cumulative-compact/aa429a9900ccb997466cbf50b2e0d798210c3312e671905d1033d185d1a5db35.json': '11fd84dd815118c1cab7dae4764ecafff6d06acc392a546690e9455834cb53d1',
    'release-notes/play-cumulative-compact/ca7db993c51ae834c059b7ea0b8089b90af16c5886f39a21e76bcce43d5ff29b.json': '63bf3aca77e24651901f1a033d9ffa4e8cacd55d0a00eebf930119596531e709',
    'release-notes/play-cumulative-compact/f6d764582a4c5c46b74104e92cd92f492b24ac441749b640450dbb0c2680d445.json': '129541ed06fad5e1a6d2b9e546c5afe061adbb7af549c983221c7c78a10ecaae',
    'release-notes/play-cumulative-compound/README.md': '3908c0deccdd3f78051976a016fd7be2e289075398f56a23af1e46827d453300',
    'release-notes/play-cumulative-compound/e554090006a6d8ed4229c5eff98a6402bef9569b49f91980e6af7e1b0c065692.json': '366a50bd64827a8286bc1e662ee12a59e303d58256f6fee68b2e91a67fa2307e',
    'release-notes/play-cumulative-historical-scope/0.1.0-alpha.379.json': '72dac126777c9882926992cbe516e70fb7d8277e5996c582d85359498d72e725',
    'release-notes/play-cumulative-historical-scope/README.md': '5ec7cd49ab6b2a7a1b75ec4cfd9863f4bdf65456743ce103dd21288700e72270',
    'release-notes/play-cumulative-qualification-scope/README.md': '4a8de4a5ae1ff69dc604e4bcbe8af408d1f9aff84cb258f222a0926f529b1972',
}
PLAY_CUMULATIVE_CONTROL_PATHS = frozenset(PLAY_CUMULATIVE_CONTROL_CONTENT) | {"packaging/sync-repository-changelog.py"}


def is_exact_play_cumulative_control(git,before,after):
    if before != PLAY_CUMULATIVE_CONTROL_BASE or not re.fullmatch(r"[0-9a-f]{40}",after):
        return False
    try:
        changed = set(git("diff","--no-renames","--name-only",before,after).decode().splitlines())
        if changed != PLAY_CUMULATIVE_CONTROL_PATHS:
            return False
        for path,digest in PLAY_CUMULATIVE_CONTROL_CONTENT.items():
            row = git("ls-tree","-z",after,"--",path)
            if re.fullmatch(rb"100644 blob [a-f0-9]{40}\t" + re.escape(path.encode()) + rb"\0",row) is None:
                return False
            if hashlib.sha256(git("show",after + ":" + path)).hexdigest() != digest:
                return False
        return True
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError):
        return False


# Exact public history capacity control; no new app package.
PUBLIC_HISTORY_CAPACITY_CONTENT = {'packaging/public_release_history.py': 'ebea643badbdc7b4ace804afe1d412d08c22a2b6c103d59e7f853ed66fa0c6fa', 'packaging/test/test_public_release_history.py': '0e7983bfa2368ccde2e68fa866c26872a75cf9cff766e802e66be67a1268590d', 'docs/milestones/PUBLIC_HISTORY_CAPACITY.md': '93d30e3f88463d495ed4c2c1c3c416c8f1222bbc65505830af08e8b35433587c', 'packaging/tests/test_public_history_capacity_no_release.py': 'a770fe7378bc89d200b2f7f974a500232578b76f4581ba364a35f56eb8847509', 'release-notes/fragments/fix-public-release-history-capacity.txt': '6aa1bc2cd07fb359e939562e60fa3c9e2f8bc006022e37bc2be1afce21cd693f', 'release-notes/localized-fragments.json': 'eb2c41fbc5f8dac750a4e20038ee8a1dafdf889a981c0809fbc993b53e5ed7da'}
PUBLIC_HISTORY_CAPACITY_PATHS = frozenset(PUBLIC_HISTORY_CAPACITY_CONTENT) | {'packaging/sync-repository-changelog.py'}

def is_exact_public_history_capacity(git,before,after):
    if before!='a42079fbc6c92a9db13de564ff4b4b5f0543082f' or not re.fullmatch(r'[0-9a-f]{40}',after):return False
    try:
        if set(git('diff','--no-renames','--name-only',before,after).decode().splitlines())!=PUBLIC_HISTORY_CAPACITY_PATHS:return False
        return all(hashlib.sha256(git('show',after+':'+path)).hexdigest()==digest for path,digest in PUBLIC_HISTORY_CAPACITY_CONTENT.items())
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError):return False

# Exact combined inactive Play note and bounded history control. The two
# original independently tested control ranges remain intact. This joint
# range does not admit any product, SDK, provider or signing change.
PLAY_HISTORY_CONTROL_BASE = "ff7156bad23fd247c2536ab3e828e9367910f77b"
PLAY_HISTORY_CONTROL_CLASSIFIER_SHA256 = "855739cb783bc87f835ff633627f7879a5c7f22a2d4add7dc5eb53ef664d37a1"
PLAY_HISTORY_CONTROL_CONTENT = {
    'docs/milestones/PUBLIC_HISTORY_CAPACITY.md': '93d30e3f88463d495ed4c2c1c3c416c8f1222bbc65505830af08e8b35433587c',
    'packaging/play/cumulative_compact.py': '1f5bd06378b595c005b3c37aa3bcbcae975cc845a52eb3b2d90d2dd3e9f9cad5',
    'packaging/play/cumulative_compound.py': 'c332bf81f9705476e5093a901c4f4c98b45aefd10cf419b5ce74e04e7cde2986',
    'packaging/play/cumulative_historical_scope.py': '4d3f121f826b0c699141db7b0967a78d4aef15d9226263a0a2981e73fa879e92',
    'packaging/play/cumulative_notes.py': '2e1cd2106d86fe85a81c5597e6d82ebc145ee7032e88e9e630d6e6d00d37718e',
    'packaging/play/cumulative_qualification_scope.py': '9ef98888035c1dded14b0fc7b9b29c58036d188598fa6781eadfee8a13ea6f99',
    'packaging/play/test_cumulative_compact.py': '63f2fdf7e871b79086e2be536e8d333468faca00d5fc5937faa66f35c090a2db',
    'packaging/play/test_cumulative_compound.py': 'abe53641a379993079bd62835c5475946439164f2cbeef0b92d26f2b9328467d',
    'packaging/play/test_cumulative_historical_scope.py': '222cb1bf78242c831b8956a7db918eecec46f15d700a3feb865bae1b72e270f5',
    'packaging/play/test_cumulative_qualification_scope.py': 'bb0b2a8ede2bd365438f0477539be012e6ec19fa39ed42cdaa89e15231dfc079',
    'packaging/public_release_history.py': 'ebea643badbdc7b4ace804afe1d412d08c22a2b6c103d59e7f853ed66fa0c6fa',
    'packaging/test/test_public_release_history.py': '0e7983bfa2368ccde2e68fa866c26872a75cf9cff766e802e66be67a1268590d',
    'packaging/tests/test_play_cumulative_control_no_release.py': '38dee8d7ab635afd28a8efbea35c0c634a61987007c7962624b45143cd6dfe63',
    'packaging/tests/test_play_history_combined_no_release.py': '92ec16131a832bcad55882dd95c789fa2af12e1f6f415fe2fb769484ecb56b04',
    'packaging/tests/test_public_history_capacity_no_release.py': 'a770fe7378bc89d200b2f7f974a500232578b76f4581ba364a35f56eb8847509',
    'release-notes/fragments/fix-play-cumulative-note-review.txt': '5a1e16a8033cafc29c3a7916bbdda7bb493a7ae5354c6ede93c4dfbbe29f748a',
    'release-notes/fragments/fix-public-release-history-capacity.txt': '6aa1bc2cd07fb359e939562e60fa3c9e2f8bc006022e37bc2be1afce21cd693f',
    'release-notes/localized-fragments.json': '17851b9a48f0b66a6a6bea623b7a891216dc9c201777af2abf1ad49f077769e6',
    'release-notes/play-cumulative-compact/18c3c85527cc7e98f66f95e9ba0138ed5e695db01ea41e9eabe18947921f7ddb.json': '31548be3cec7802f07a46cb425f372ec44780ca8cd5716bccc007dbdda0cfdb4',
    'release-notes/play-cumulative-compact/3630dceb5327afdd600777ae5ffef95348761b022e285d15ebf71155fab29f56.json': '7a92abe7751a9e61fef85b526df1e74c97539a39e650a77c07bec6473ecfc6e3',
    'release-notes/play-cumulative-compact/aa429a9900ccb997466cbf50b2e0d798210c3312e671905d1033d185d1a5db35.json': '11fd84dd815118c1cab7dae4764ecafff6d06acc392a546690e9455834cb53d1',
    'release-notes/play-cumulative-compact/ca7db993c51ae834c059b7ea0b8089b90af16c5886f39a21e76bcce43d5ff29b.json': '63bf3aca77e24651901f1a033d9ffa4e8cacd55d0a00eebf930119596531e709',
    'release-notes/play-cumulative-compact/f6d764582a4c5c46b74104e92cd92f492b24ac441749b640450dbb0c2680d445.json': '129541ed06fad5e1a6d2b9e546c5afe061adbb7af549c983221c7c78a10ecaae',
    'release-notes/play-cumulative-compound/README.md': '3908c0deccdd3f78051976a016fd7be2e289075398f56a23af1e46827d453300',
    'release-notes/play-cumulative-compound/e554090006a6d8ed4229c5eff98a6402bef9569b49f91980e6af7e1b0c065692.json': '366a50bd64827a8286bc1e662ee12a59e303d58256f6fee68b2e91a67fa2307e',
    'release-notes/play-cumulative-historical-scope/0.1.0-alpha.379.json': '72dac126777c9882926992cbe516e70fb7d8277e5996c582d85359498d72e725',
    'release-notes/play-cumulative-historical-scope/README.md': '5ec7cd49ab6b2a7a1b75ec4cfd9863f4bdf65456743ce103dd21288700e72270',
    'release-notes/play-cumulative-qualification-scope/README.md': '4a8de4a5ae1ff69dc604e4bcbe8af408d1f9aff84cb258f222a0926f529b1972',
}
PLAY_HISTORY_CONTROL_PATHS = frozenset(PLAY_HISTORY_CONTROL_CONTENT) | {"packaging/sync-repository-changelog.py"}


def is_exact_play_history_control(git,before,after):
    if before != PLAY_HISTORY_CONTROL_BASE or not re.fullmatch(r"[0-9a-f]{40}",after):
        return False
    try:
        if set(git("diff","--no-renames","--name-only",before,after).decode().splitlines()) != PLAY_HISTORY_CONTROL_PATHS:
            return False
        for path in PLAY_HISTORY_CONTROL_PATHS:
            row = git("ls-tree","-z",after,"--",path)
            if re.fullmatch(rb"100644 blob [a-f0-9]{40}\t" + re.escape(path.encode()) + rb"\0",row) is None:
                return False
            raw = git("show",after + ":" + path)
            if path == "packaging/sync-repository-changelog.py":
                # Bind the exact classifier too, canonicalizing only its own
                # single self-digest literal (which must equal the pinned value).
                field = b'PLAY_HISTORY_CONTROL_CLASSIFIER_SHA256 = "' + PLAY_HISTORY_CONTROL_CLASSIFIER_SHA256.encode() + b'"'
                if raw.count(field) != 1:
                    return False
                canonical = raw.replace(field, b'PLAY_HISTORY_CONTROL_CLASSIFIER_SHA256 = "' + b"0" * 64 + b'"', 1)
                expected = PLAY_HISTORY_CONTROL_CLASSIFIER_SHA256
            else:
                canonical,expected = raw,PLAY_HISTORY_CONTROL_CONTENT[path]
            if hashlib.sha256(canonical).hexdigest() != expected:
                return False
        return True
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError):
        return False


def is_exact_reviewed_play_history_control(git,before,after):
    # Only this exact known union and independently reviewed control/receipt
    # topology. This classifier cannot establish release eligibility. Actual
    # normal PR and prior/current native/CI are independently verified by the
    # original release-policy path.
    import guided_android_release_policy as policy
    if before!=policy.HISTORY_BASE or not re.fullmatch(r'[0-9a-f]{40}',after):return False
    try:
        raw=git('show',after+':'+policy.HISTORY_RECEIPT)
        review=policy.history_control_graph(git,after,raw)
        # One independently reviewed recovery of the actual failed .384
        # freeze must take the ordinary protected-main release path instead.
        return review['scope']==policy.HISTORY_SCOPE
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError):return False



# Exact reviewed Alpha.389 Apple product parity floor metadata only. The
# established planner still verifies the public release, first-parent source,
# actual queue dispatch, native signed package and provider preflight gates.
APPLE389_PARITY_FLOOR_BASE = "38c19c15390b97b52b27412696a0c6d36ebc7969"
APPLE389_PARITY_FLOOR_CONTENT = {'packaging/apple/public-store-delivery-standing-policy.json': '6e8191592b214321a39e8b9195c4b2e34f8fadd62e50cd9ffa22d9aa610b5103', 'packaging/tests/test_apple389_parity_floor_control.py': '8f38137263bdc9a5d57640ef31b61817eea4268d5cb096751c1d88110df76a6e', 'packaging/apple/tests/test_public_store_delivery_queue.py': 'ec58fee38e59a4242d8da2d292d371c3ea37e5283510e8197056583e8c68a828', 'packaging/evidence/ordinary-apple-guided/alpha389-ios-parity-floor.json': '0aa6545d82f8ae2f7e3822f8235676e983de80e1d84e9d82832ab602c7b38d51', 'packaging/evidence/ordinary-apple-guided/alpha389-mac_os-parity-floor.json': '77c262eba3ad871dd6c19b432fdaf06bb3c2759c2c46f5d6d857ec9ff14e2cd0', 'release-notes/fragments/install-apple-389-parity-floor.txt': '73a587868ccd2643f9a3bda15e8e194b1c006712cb753a7f47bc1a531496b540', 'release-notes/localized-fragments.json': 'ab853082878d68c901438d94b0e83287574b65963c5fbb62b095118c822c8daf'}
APPLE389_PARITY_FLOOR_CLASSIFIER_SHA256 = "9fb29d546abe00cf97196407e75e0d30596bbbe1cd29a27acee94b22f5ea5ca5"
APPLE389_PARITY_FLOOR_PATHS = frozenset(APPLE389_PARITY_FLOOR_CONTENT) | {"packaging/sync-repository-changelog.py"}


def is_exact_apple389_parity_floor(git,before,after):
    if before!=APPLE389_PARITY_FLOOR_BASE or not re.fullmatch(r'[0-9a-f]{40}',after):return False
    try:
        if set(git('diff','--no-renames','--name-only',before,after).decode().splitlines())!=APPLE389_PARITY_FLOOR_PATHS:return False
        for path in APPLE389_PARITY_FLOOR_PATHS:
            row=git('ls-tree','-z',after,'--',path)
            if re.fullmatch(rb'100644 blob [a-f0-9]{40}\t'+re.escape(path.encode())+rb'\0',row) is None:return False
            raw=git('show',after+':'+path)
            if path=='packaging/sync-repository-changelog.py':
                field=b'APPLE389_PARITY_FLOOR_CLASSIFIER_SHA256 = "'+APPLE389_PARITY_FLOOR_CLASSIFIER_SHA256.encode()+b'"'
                if raw.count(field)!=1:return False
                raw=raw.replace(field,b'APPLE389_PARITY_FLOOR_CLASSIFIER_SHA256 = "'+b'0'*64+b'"',1)
                expected=APPLE389_PARITY_FLOOR_CLASSIFIER_SHA256
            else:expected=APPLE389_PARITY_FLOOR_CONTENT[path]
            if hashlib.sha256(raw).hexdigest()!=expected:return False
        return True
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError):return False


# Exact reviewed Alpha.389 Apple dispatch receipt recovery metadata only. The
# established planner still verifies the public release, first-parent source,
# actual queue dispatch, native signed package and provider preflight gates.
APPLE389_QUEUE_RECOVERY_BASE = "39d6de4baa53fe3c12165abef56c6398417be077"
APPLE389_QUEUE_RECOVERY_CONTENT = {'packaging/apple/public-store-delivery-queue.py': '6070d30be7a555cc388da8abd2c5eeded2af8d67f500c055c4c6df8347ecceb3', 'packaging/apple/tests/test_public_store_delivery_queue.py': '0377c71d91b794120d0bff92b44e1e055420739532d5ca1f6cdeeca095c7286a', 'packaging/tests/test_apple389_parity_floor_control.py': 'cc0db76522a9a0e023fb283eef8631399e3ad29f5f812b7e98bba94bc03982b1', 'packaging/guided_android_release_policy.py': '40588de3850f64dd4bb3be919e7095beb116b848828eecc86fd9e55d2e61e8f0', 'packaging/play/admission.py': 'e90f3d23528277ba4dc595effc52d26c826a4ad1b3ff69298906c209ec8a1c09', 'release-notes/fragments/fix-apple-dispatch-receipt-recovery.txt': 'fe5a87782cf375be87cc1a87c9aef47311f4f6d1c4a484bc8c96315757e18ee3', 'release-notes/localized-fragments.json': '96039eb35179fb3ca44b4e79774e3f45c850c806a0649b9add4dd4f71cb68f6d', 'packaging/tests/test_apple389_queue_recovery_control.py': 'db81d60c957418a77d90429f8e10779e43e13a1a8da894078b89c7bff3f6317c'}
APPLE389_QUEUE_RECOVERY_CLASSIFIER_SHA256 = "4c074d6cf14453226e535640ad1d9b3912f7f65a45b8c654939d40ca3ee49896"
APPLE389_QUEUE_RECOVERY_PATHS = frozenset(APPLE389_QUEUE_RECOVERY_CONTENT) | {"packaging/sync-repository-changelog.py"}


def is_exact_apple389_queue_recovery(git,before,after):
    if before!=APPLE389_QUEUE_RECOVERY_BASE or not re.fullmatch(r'[0-9a-f]{40}',after):return False
    try:
        if set(git('diff','--no-renames','--name-only',before,after).decode().splitlines())!=APPLE389_QUEUE_RECOVERY_PATHS:return False
        for path in APPLE389_QUEUE_RECOVERY_PATHS:
            row=git('ls-tree','-z',after,'--',path)
            if re.fullmatch(rb'100644 blob [a-f0-9]{40}\t'+re.escape(path.encode())+rb'\0',row) is None:return False
            raw=git('show',after+':'+path)
            if path=='packaging/sync-repository-changelog.py':
                field=b'APPLE389_QUEUE_RECOVERY_CLASSIFIER_SHA256 = "'+APPLE389_QUEUE_RECOVERY_CLASSIFIER_SHA256.encode()+b'"'
                if raw.count(field)!=1:return False
                raw=raw.replace(field,b'APPLE389_QUEUE_RECOVERY_CLASSIFIER_SHA256 = "'+b'0'*64+b'"',1)
                expected=APPLE389_QUEUE_RECOVERY_CLASSIFIER_SHA256
            else:expected=APPLE389_QUEUE_RECOVERY_CONTENT[path]
            if hashlib.sha256(raw).hexdigest()!=expected:return False
        return True
    except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError):return False


def is_no_release(git,before,after):
    return is_exact_apple389_queue_recovery(git,before,after) or is_exact_apple389_parity_floor(git,before,after) or is_reconciliation(git,before,after) or is_apple_copyright_only(git,before,after) or is_tvos_private_proof_only(git,before,after) or is_exact_tvos_store_upload_control(git,before,after) or is_exact_tvos_363_private_recovery(git,before,after) or is_exact_tvos_363_public_usage_control(git,before,after) or is_exact_tvos_363_store_upload_control(git,before,after) or is_exact_tvos_363_preflight_auth_control(git,before,after) or is_exact_tvos_364_private_recovery(git,before,after) or is_exact_tvos_364_store_upload_control(git,before,after) or is_exact_public_store_source_control(git,before,after) or is_exact_public_store_frozen_prepare_fix(git,before,after) or is_exact_public_store_marketing_fix(git,before,after) or is_exact_public_store_direct_delivery(git,before,after) or is_exact_public_store_standing_delivery(git,before,after) or is_exact_public_store_queue_origin_fix(git,before,after) or is_exact_play_cumulative_control(git,before,after) or is_exact_public_history_capacity(git,before,after) or is_exact_play_history_control(git,before,after) or is_exact_reviewed_play_history_control(git,before,after)


def main():
    cli=argparse.ArgumentParser(description=__doc__);cli.add_argument('--repo',type=Path,default=Path.cwd());cli.add_argument('--output',type=Path);cli.add_argument('--receipt',type=Path);cli.add_argument('--locale-output-dir',type=Path);cli.add_argument('--is-reconciliation',nargs=2,metavar=('BEFORE','AFTER'));cli.add_argument('--is-no-release',nargs=2,metavar=('BEFORE','AFTER'));a=cli.parse_args()
    git=lambda *args:subprocess.check_output(['git','--no-replace-objects','-C',str(a.repo),*args],text=True)
    if a.is_reconciliation or a.is_no_release:
        raw_git=lambda *args:subprocess.check_output(['git','--no-replace-objects','-C',str(a.repo),*args],stderr=subprocess.DEVNULL)
        check=is_no_release if a.is_no_release else is_reconciliation
        print('true' if check(raw_git,*(a.is_no_release or a.is_reconciliation)) else 'false')
        return
    if not a.output or not a.receipt:cli.error('--output and --receipt required')
    try:
        base=git('rev-parse','HEAD').strip();parents=git('rev-list','--first-parent',base).splitlines()
        # Fetch current public lightweight tag identities, not potentially stale local tags.
        refs=git('ls-remote','--tags','origin','refs/tags/v0.1.0-alpha.*').splitlines()
        tags={tag.removeprefix('refs/tags/'):sha for sha,tag in (r.split() for r in refs) if TAG.fullmatch(tag.removeprefix('refs/tags/')) and re.fullmatch(r'[0-9a-f]{40}',sha)}
        records=subprocess.check_output(['gh','api','--paginate',f'repos/{REPO}/releases?per_page=100','--jq','.[]'],text=True)
        tracked=(a.repo/'CHANGELOG.md').read_text(encoding='utf-8');result,latest,source,snapshot,n=reconcile(tracked,[json.loads(l) for l in records.splitlines()],tags,parents)
        generated={}
        if a.locale_output_dir:
            features=load_feature_templates(a.repo)
            generated={Path(path).name:reconcile_pack(result,(a.repo/path).read_bytes(),locale,features) for locale,path in PACK_PATHS.items()}
            a.locale_output_dir.mkdir(parents=True,exist_ok=True)
            for name,raw in generated.items():(a.locale_output_dir/name).write_bytes(raw)
        a.output.write_bytes(result.encode('utf-8'));a.receipt.write_text(json.dumps({'base':base,'latest_published':f'v0.1.0-alpha.{latest}','release_source':source,'frozen_sha256':snapshot,'changelog_sha256':hashlib.sha256(result.encode()).hexdigest(),'inserted':n,'locale_sha256':{name:hashlib.sha256(raw).hexdigest() for name,raw in generated.items()}},sort_keys=True)+'\n')
        print(f'SYNC_REPOSITORY_CHANGELOG_VERIFIED latest={latest} inserted={n}')
    except (ValueError,OSError,KeyError,subprocess.CalledProcessError) as e:cli.error(str(e))

if __name__=='__main__':main()
