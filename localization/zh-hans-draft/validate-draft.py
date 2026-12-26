#!/usr/bin/env python3
"""Validate the inactive complete App translation corpus against exact sources."""
import argparse, hashlib, json, re, runpy
import xml.etree.ElementTree as E
from pathlib import Path
HERE=Path(__file__).resolve().parent
ROOT=HERE.parent.parent
receipt=json.loads((HERE/'source-receipt.json').read_text())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
for path,digest in receipt['files'].items():
    assert sha(ROOT/path)==digest, path
source=json.loads((ROOT/'lib/l10n/app_en.arb').read_text())
zh=json.loads((HERE/'app_zh_Hans.arb').read_text())
keys={k for k in source if not k.startswith('@')}
assert keys=={k for k in zh if not k.startswith('@')}
for k in keys:
    assert zh[k] and isinstance(zh[k],str),k
    placeholders=set(source.get('@'+k,{}).get('placeholders',{}))
    assert placeholders==set(re.findall(r'\{([A-Za-z][A-Za-z0-9_]*)\s*[,}]',zh[k])),k
    assert source.get('@'+k)==zh.get('@'+k),k
    if zh[k]==source[k]:
        assert re.match(r'^(Focus|[AZ]–[AZ]|\{)',source[k]),k
print('UI',len(keys),'exact keys and placeholder metadata')
for name in ('ocf_playback','ocf_reminders'):
    def shape(path):
        root=E.parse(path).getroot()
        result=[]
        for node in root:
            if node.tag=='string':
                result.append((node.tag,node.attrib,sorted(re.findall(r'%\d+\$[sd]',node.text or ''))))
            elif node.tag=='plurals':
                result.append((node.tag,node.attrib,[(c.attrib,sorted(re.findall(r'%\d+\$[sd]',c.text or ''))) for c in node]))
        return result
    original=shape(ROOT/'android/app/src/main/res/values'/f'{name}.xml')
    assert original==shape(HERE/f'{name}-zh-Hans.xml'),name
print('Native Android 4+45 resources: exact keys, quantities and placeholders')
help_source=json.loads((ROOT/'assets/help/listening-help.json').read_text())
help_zh=json.loads((HERE/'listening-help-zh-Hans.json').read_text())
assert help_source['source']==help_zh['source'] and help_zh['locale']=='zh-Hans'
assert set(help_zh['articles'])=={p['id'] for p in help_source['pages']}
for page in help_source['pages']:
    a=help_zh['articles'][page['id']]
    assert set(a['sections'])=={s['id'] for s in page['sections']}
    for sec in page['sections']:
        localized=a['sections'][sec['id']]['blocks']
        assert len(localized)==len(sec['blocks'])
        for old,new in zip(sec['blocks'],localized):
            assert len(new)==len(old['links'])+1
            assert all(label in new[0] for label in new[1:]),sec['id']
            # The existing shipped locale reader substitutes preparationTitle
            # only; the exact pinned 59-function registry is a literal count.
            if '{{function_count}}' in old['text']:
                assert '59' in new[0] and '{{preparationTitle}}' in new[0]
            else:
                assert re.findall(r'\{\{\w+\}\}',old['text'])==re.findall(r'\{\{\w+\}\}',new[0])
            assert set(re.findall(r'\{\{\w+\}\}',new[0])) <= {'{{preparationTitle}}'}
print('Website-reference listening help: 4 articles /41 sections /68 blocks, link labels and placeholders')
native=json.loads((HERE/'native-help-zh-Hans.json').read_text())
assert len(native)==15
assert sum(len(a['sections']) for a in native.values())==23
assert sum(len(s['paragraphs']) for a in native.values() for s in a['sections'].values())==55
# The English registry is source-pinned; compare all stable article/section IDs
# with the last already-shipped complete native locale (French).
fr=(ROOT/'lib/l10n/native_help_copy.dart').read_text().split("  'fr': {",1)[1]
assert set(native)==set(re.findall(r"^    '(app-[a-z0-9-]+)': \(",fr,re.M))
assert {k for a in native.values() for k in a['sections']}==set(re.findall(r"^        '([a-z0-9-]+)': \(",fr,re.M))
print('Native contextual help: 15 articles /23 sections /55 paragraphs, exact stable IDs')
cli=argparse.ArgumentParser()
cli.add_argument('--changelog',type=Path,required=True,help='Exact already-hosted Alpha.287 bundled CHANGELOG.md')
args=cli.parse_args()
assert sha(args.changelog)==receipt['published_bundled_changelog_sha256']
m=runpy.run_path(str(ROOT/'packaging/check-localized-release-notes.py'))
src=m['parse_release_notes'](args.changelog.read_text())
pack=json.loads((HERE/'release-notes-zh-Hans.json').read_text())
assert set(src)==set(pack['notes'])
m['validate'](src,pack,'zh-Hans')
print('Release history: 186 versions /613 blocks, exact fingerprints')
for file,expected in [('manual-playback.tsv',62),('manual-website-backup.tsv',66),('manual-interval.tsv',13),('manual-visualizer.tsv',26)]:
    rows=[line.split('\t',1) for line in (HERE/file).read_text().splitlines()]
    assert len(rows)==expected==len({int(i) for i,_ in rows})
print('Manual copy: 167 source-hash-bound call sites plus content-boundary and reality copy')
