#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Read-only local drift checks for reviewed guided recording cue records.

This checks stored metadata/receipt consistency, not listening, file playback,
publication approval, or real-device qualification. It neither fetches media nor
reconstructs narration. Supply independently verified local manifests only.
"""
import argparse
import hashlib
import json
import re
from decimal import Decimal, ROUND_HALF_UP
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HEX = re.compile(r'[0-9a-f]{64}\Z')
ASSET = re.compile(r'asset-[0-9a-f]{64}\Z')
PHASE = re.compile(r'[a-z0-9-]{1,48}\Z')
SCENES = {'conversionBox', 'energyBall', 'rebal', 'energyBar', 'livingBodyMap',
          'chakras', 'settle', 'relaxation', 'resonantTuning', 'focusTen'}
MAX_JSON = 8 * 1024 * 1024


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def read(path):
    require(path.stat().st_size <= MAX_JSON, f'oversized input: {path.name}')
    return path.read_bytes()


def unique_object(pairs):
    row = {}
    for key, value in pairs:
        require(key not in row, 'duplicate JSON field')
        row[key] = value
    return row


def parse(data):
    return json.loads(data, object_pairs_hook=unique_object,
                      parse_constant=lambda _: (_ for _ in ()).throw(ValueError('invalid JSON number')))


def embedded(data):
    # Source-controlled raw Dart JSON records, not a general Dart parser.
    rows = re.findall(r"r'''(\{.*?\})'''", data.decode('utf-8'), re.S)
    require(bool(rows), 'compiled records missing')
    return [parse(row) for row in rows]


def valid_digest(value):
    return isinstance(value, str) and HEX.fullmatch(value) is not None


def validate_asset(asset):
    require(isinstance(asset, list) and len(asset) == 3 and
            isinstance(asset[0], str) and ASSET.fullmatch(asset[0]) and
            valid_digest(asset[1]) and type(asset[2]) is int and
            0 < asset[2] <= 86400000, 'invalid reviewed encoding identity')


def validate_cues(cues, duration):
    require(isinstance(cues, list) and 0 < len(cues) <= 512, 'invalid cue count')
    prior = 0
    for cue in cues:
        require(isinstance(cue, dict) and set(cue) == {'scene', 'phase', 'startMs', 'endMs'}
                and cue['scene'] in SCENES and isinstance(cue['phase'], str)
                and PHASE.fullmatch(cue['phase']) and type(cue['startMs']) is int
                and type(cue['endMs']) is int and prior <= cue['startMs'] < cue['endMs'] <= duration,
                'invalid cue scene/phase or overlapping/out-of-bounds interval')
        prior = cue['endMs']


def verify_source(root):
    docs, lib = root/'docs', root/'lib'
    prep_raw = read(docs/'visual-recording-preparation-receipt.json')
    energy_raw = read(docs/'visual-recording-energy-ball-receipt.json')
    prep, energy = parse(prep_raw), parse(energy_raw)
    require(prep['schema'] == energy['schema'] == 1 and
            prep['priorEnergyBallReceiptSha256'] == digest(energy_raw), 'prior Energy Ball receipt drift')
    require(all(valid_digest(prep[k]) for k in ['catalogSha256', 'siteBuildReceiptSha256']), 'invalid catalog receipt digest')
    require(all(valid_digest(energy[k]) for k in ['manifestSha256', 'captionVttSha256', 'captionSrtSha256', 'technicalReceiptSha256']), 'invalid Energy Ball provenance')
    compiled = read(lib/'reviewed_preparation_cues.dart')
    pinned = re.findall(rb"const reviewedPreparationCueReceiptSha = '([a-f0-9]{64})';", compiled)
    require(pinned == [digest(prep_raw).encode()], 'compiled preparation receipt hash drift')
    generated = embedded(compiled)
    sessions = prep['sessions']
    require(generated == [{'assets': s['assets'], 'manifest': s['publicationManifestSha256'], 'cues': s['cues']} for s in sessions], 'compiled preparation cue rows drift')
    seen = set()
    for s in sessions:
        require(isinstance(s['tag'], str) and s['tag'] and valid_digest(s['publicationManifestSha256']) and
                valid_digest(s['captionSha256']) and valid_digest(s['technicalReceiptSha256']) and
                ASSET.fullmatch(s['captionAssetId']) and type(s['captionEventCount']) is int and s['captionEventCount'] > 0,
                'invalid reviewed preparation provenance')
        require(len(s['assets']) == 2, 'missing exact MP3/FLAC pair')
        for asset in s['assets']:
            validate_asset(asset)
            require(asset[0] not in seen, 'duplicate preparation encoding')
            seen.add(asset[0])
            validate_cues(s['cues'], asset[2])
    originals = embedded(read(lib/'visual_recording_cues.dart'))
    require(len(originals) == 2, 'historical Energy Ball encoding count changed')
    energy_ids = set()
    for item in originals:
        asset = [item['assetId'], item['assetSha'], item['durationMs']]
        validate_asset(asset)
        require(item['schema'] == 1 and item['sourceCueReceiptSha'] == digest(energy_raw) and
                item['publicationManifestSha'] == energy['manifestSha256'] and item['cues'] == energy['rows'],
                'compiled historical Energy Ball record drift')
        require(asset[0] not in energy_ids, 'duplicate historical encoding')
        energy_ids.add(asset[0])
        validate_cues(item['cues'], asset[2])
    return sessions, originals, energy


def canonical_manifest_sha(m):
    # Match Audio/website scripts/publication.py canonical_bytes, not file whitespace.
    return digest((json.dumps(m, ensure_ascii=False, sort_keys=True, separators=(',', ':'),
                              allow_nan=False) + '\n').encode())


def millis(value):
    require(type(value) in (int, float) and 0 < value <= 86400, 'invalid publication duration')
    return int((Decimal(str(value)) * 1000).quantize(Decimal('1'), rounding=ROUND_HALF_UP))


def verify_manifest(m, sessions, originals, energy):
    require(m['schema_version'] == 1 and m['repository'] == 'ocfproject-org/open-consciousness-functions-audio', 'wrong publication schema/repository')
    sha = canonical_manifest_sha(m)
    assets = {a['asset_id']: a for a in m['assets']}
    require(len(assets) == len(m['assets']), 'duplicate publication asset ID')
    matched = 0
    for s in sessions:
        if s['publicationManifestSha256'] != sha:
            continue
        require(s['tag'] == m['tag'], 'publication tag mismatch')
        identities = []
        formats = set()
        for asset in s['assets']:
            a = assets[asset[0]]
            formats.add(a['format'])
            require(a['sha256'] == asset[1] and a['format'] in ('mp3', 'flac') and
                    millis(a['session']['duration_seconds']) == asset[2], 'publication encoding identity/duration mismatch')
            session = a['session']
            require(session['function_id'] == s['functionId'] and
                    session['kind'] == ('preparation-learning' if s['functionId'] is None else 'function'), 'publication semantic identity mismatch')
            require(a['provenance']['technical_receipt_sha256'] == s['technicalReceiptSha256'], 'technical receipt mismatch')
            identities.append(tuple(session[k] for k in ('kind', 'function_id', 'locale', 'voice_id', 'edition')))
        require(formats == {'mp3', 'flac'} and identities[0] == identities[1], 'publication sibling identity mismatch')
        caption = assets[s['captionAssetId']]
        require(caption['format'] in ('vtt', 'srt') and caption['sha256'] == s['captionSha256'], 'caption identity mismatch')
        matched += 1
    if energy['manifestSha256'] == sha:
        require(energy['tag'] == m['tag'], 'historical Energy Ball tag mismatch')
        for item in originals:
            a = assets[item['assetId']]
            require(a['sha256'] == item['assetSha'] and millis(a['session']['duration_seconds']) == item['durationMs'] and
                    a['provenance']['technical_receipt_sha256'] == energy['technicalReceiptSha256'], 'historical Energy Ball identity mismatch')
        for fmt, key in [('vtt', 'captionVttSha256'), ('srt', 'captionSrtSha256')]:
            require(any(a['format'] == fmt and a['sha256'] == energy[key] for a in assets.values()), 'historical Energy Ball caption mismatch')
        matched += 1
    require(matched > 0, 'supplied manifest not bound to a reviewed cue receipt')
    return matched


def check_paths(root, paths, name):
    for path in paths:
        require((root/path).is_file(), f'{name} contract path missing: {path}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--app-root', type=Path, default=ROOT)
    parser.add_argument('--core-root', type=Path)
    parser.add_argument('--audio-root', type=Path)
    parser.add_argument('--publication', type=Path, action='append', default=[])
    args = parser.parse_args()
    try:
        rows, originals, energy = verify_source(args.app_root)
        matched = sum(verify_manifest(parse(read(p)), rows, originals, energy) for p in args.publication)
        if args.core_root:
            check_paths(args.core_root, ['AGENTS.md', 'docs/AUDIO_PIPELINE.md', 'docs/PUBLIC_AUDIO_EXPORT.md',
                        'scripts/ocf_tools/listener_text.py', 'scripts/ocf_tools/complete_session.py',
                        'schemas/public-export-candidate.schema.json', 'schemas/timed-transcript.schema.json'], 'Core')
        if args.audio_root:
            check_paths(args.audio_root, ['AGENTS.md', 'docs/PUBLICATION.md', 'scripts/publication.py',
                        'scripts/import_candidates.py', 'scripts/catalog.py', 'scripts/refresh_catalog.py'], 'Audio')
    except (OSError, ValueError, KeyError, TypeError, ArithmeticError) as exc:
        parser.exit(1, f'Guided cue sync check failed: {exc}\n')
    print(f'Local cue sync PASS: {len(rows)} preparation pairs, {len(originals)} historical Energy Ball encodings; {len(args.publication)} supplied manifests / {matched} matching review groups.')
    print('No media fetched; no timing review, publication approval, installed playback or native parity claimed.')


if __name__ == '__main__':
    main()
