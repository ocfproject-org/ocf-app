#!/usr/bin/env python3
"""Export provisional Spanish text from one pinned public OCF core checkout."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys

import yaml

app = Path(__file__).resolve().parents[1]
core = Path(sys.argv[1]).resolve()
revision = subprocess.check_output(['git', '-C', core, 'rev-parse', 'HEAD'], text=True).strip()
if revision != sys.argv[2] or subprocess.check_output(
    ['git', '-C', core, 'status', '--porcelain', '--untracked-files=no'], text=True
):
    raise SystemExit('A clean, exact core checkout is required.')
sys.path.insert(0, str(core))
from scripts.ocf_tools.function_text_preview import preview_function
from scripts.ocf_tools.locale import LocaleCatalog
from scripts.ocf_tools.utils import OCFError


def digest(data):
    return hashlib.sha256(data).hexdigest()


def encoded(value):
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(',', ':'))


catalog = LocaleCatalog(root=core / "locales")
if catalog.problems:
    raise SystemExit(catalog.problems)
timing_raw = (app / 'assets/personal/en-US.json').read_bytes()
timing = json.loads(timing_raw)
legacy_path = app / 'assets/previews/nutricia-complete-es.json'
legacy_raw = legacy_path.read_bytes()
legacy = {row['key']: row for row in json.loads(legacy_raw)['events']}
shared_files = (
    'shared-session-003.yaml', 'ordered-preparation-001.yaml',
    'relaxation-short-001.yaml', 'hplus-shared-session-002.yaml',
    'hplus-waking-return.yaml', 'optional-preparation-003.yaml',
)
shared_cue = {
    'hplus.shared.focus11.open.prepare': ('state.access.open', 'Activa el acceso a Once'),
    'hplus.shared.focus11.close': ('state.access.close', 'Activa el cierre del acceso a Once'),
}
shared = {}
shared_hashes = {}
for file in shared_files:
    en = yaml.safe_load((core / 'locales/en-US' / file).read_bytes())
    raw = (core / 'locales/es' / file).read_bytes()
    es = yaml.safe_load(raw)
    if es['locale'] != 'es' or es['domain'] != 'narration':
        raise SystemExit(f'Not an exact Spanish narration draft: {file}')
    shared_hashes[file] = digest(raw)
    for key, draft in es['entries'].items():
        if key not in timing['prompts'] or file == 'hplus-shared-session-002.yaml' and key != 'hplus.shared.focus20.close.ready':
            continue
        source = en['entries'][key]
        if draft['status'] != 'draft' or any(draft.get(field) != source.get(field) for field in (
            'version', 'timing', 'variables', 'cue_template'
        )) or draft.get('variables'):
            raise SystemExit(f'Incompatible shared prompt: {file}/{key}')
        text = draft['text']
        if draft.get('cue_template'):
            symbol, wording = shared_cue[key]
            prior = legacy[key]
            text = text.replace('{{ ' + symbol + ' }}', wording)
            if (prior['source'] != file or prior['text'] != text or
                    [r['symbol'] for r in prior['state_cues']] != [symbol]):
                raise SystemExit(f'Unverified preview state cue: {key}')
        elif source['text'] != timing['prompts'][key]['text']:
            raise SystemExit(f'Unexpected canonical timing wording for {key}')
        if key in shared:
            raise SystemExit(f'Ambiguous shared prompt: {key}')
        shared[key] = text

def valid(text, original):
    return bool(text.strip() and text.strip() != original.strip() and '{{' not in text and '}}' not in text)

functions, prompts, excluded = {}, {}, {}
canonical = catalog.require('en-US').localized_functions
if {f['id'] for f in timing['functions']} != set(canonical) or len(canonical) != 59:
    raise SystemExit('Unexpected canonical function inventory.')
for plan in timing['functions']:
    function_id = plan['id']
    try:
        row = preview_function('es', function_id, catalog=catalog)
    except OCFError as exc:
        excluded[function_id] = str(exc)
        continue
    payload = encoded(row)
    local = {section['key']: section['text'] for section in row['script_sections']}
    # A native template can include function-owned waking instructions not in
    # the smaller reference guide. Only exact plain entries in the same YAML
    # pair are eligible, and only if the canonical verse matches native timing.
    filename = row['source']['file']
    es_entries = yaml.safe_load((core / 'locales/es' / filename).read_bytes())['entries']
    en_entries = yaml.safe_load((core / 'locales/en-US' / filename).read_bytes())['entries']
    for key in (es_entries.keys() & en_entries.keys() & timing['prompts'].keys()) - local.keys():
        es_entry, en_entry = es_entries[key], en_entries[key]
        if (key.startswith('hplus.function.' + function_id.lower() + '.') and
                es_entry['status'] == 'draft' and
                all(es_entry.get(field) == en_entry.get(field) for field in
                    ('version', 'timing', 'variables', 'cue_template')) and
                not es_entry.get('variables') and not es_entry.get('cue_template') and
                en_entry['text'] == timing['prompts'][key]['text']):
            local[key] = es_entry['text']
    words = {}
    for section in plan['sections']:
        for event in section['events']:
            key = event['prompt']
            if key is None:
                continue
            text = local.get(key) if key.startswith('hplus.function.') else shared.get(key)
            if text is None or not valid(text, timing['prompts'][key]['text']):
                excluded[function_id] = f'No exact Spanish recording prompt for {key}'
                words = None
                break
            words[key] = text
        if words is None:
            break
    functions[function_id] = {
        'commands': [c['id'] for c in row['guide']['commands']],
        'sha256': digest(payload.encode()),
        'payload': payload,
        'selfRecord': words is not None,
    }
    if words is not None:
        for key, text in words.items():
            if key in prompts and prompts[key] != text:
                raise SystemExit(f'Ambiguous recording prompt: {key}')
            prompts[key] = text

data = {
    'schema': 'ocf-app-spanish-draft/v1',
    'locale': 'es',
    'status': 'provisional',
    'productionAuthorized': False,
    'coreRevision': revision,
    'timingSha256': digest(timing_raw),
    'sharedSourceSha256': shared_hashes,
    'legacySharedCueWitnessSha256': digest(legacy_raw),
    'functions': functions,
    'prompts': prompts,
    'excluded': excluded,
}
output = (encoded(data) + '\n').encode()
(app / 'assets/previews/spanish-function-catalog.json').write_bytes(output)
print(f'{len(functions)} text guides, {sum(f["selfRecord"] for f in functions.values())} self-record plans, {len(prompts)} prompts; SHA-256 {digest(output)}')
print(json.dumps(excluded, indent=2))
