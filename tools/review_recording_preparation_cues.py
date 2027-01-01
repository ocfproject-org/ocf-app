#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Project reviewed shared preparation windows from exact LOCAL OCF captions.

The input is the verified public site archive containing catalog.json,
site-build-receipt.json and transcripts/<companion asset ID>.vtt. No recording
bytes, network, guessed dates, caption text, or generated speech are used in
the stored result. Each encoding keeps its own exact identity and duration;
each caption's boundaries are read independently from the verified bytes.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
CAT_SHA = 'ad49e049bf49964a8ddf300a2352d58a66a4a99ccde553f6f1c1600fd2cc5eee'
SITE_SHA = '2d2c823cba0d019aaf5786170af3194255ea37c90fe737fb1347a4a1f8c14831'
LEGACY_SHA = '3b16548431a43817258a0664471592f53fb30ac401dd3994e8f78fd3cb49109c'
DART = ROOT / 'lib/reviewed_preparation_cues.dart'
RECEIPT = ROOT / 'docs/visual-recording-preparation-receipt.json'
LEGACY = ROOT / 'docs/visual-recording-energy-ball-receipt.json'

def digest(raw):
    return hashlib.sha256(raw).hexdigest()

def prefix_is(text, length, sha):
    return digest(text[:length].encode()) == sha

def exact_json(p, sha):
    raw = p.read_bytes()
    assert digest(raw) == sha, (p.name, 'unexpected identity')
    return json.loads(raw)

def milliseconds(t):
    h, n, s = t.split(':')
    return int(h)*3600000 + int(n)*60000 + int(s.replace('.', ''))

def caption_rows(archive, companion):
    p = archive / 'transcripts' / (companion['asset_id'] + '.vtt')
    raw = p.read_bytes()
    assert len(raw) == companion['size_bytes'] and digest(raw) == companion['sha256']
    vtt = raw.decode()
    rows = [(milliseconds(a), milliseconds(b), ' '.join(t.split()))
            for a, b, t in re.findall(
                r'(\d\d:\d\d:\d\d\.\d\d\d) --> (\d\d:\d\d:\d\d\.\d\d\d)\n(.*?)(?=\n\n|\Z)', vtt, re.S)]
    assert len(rows) == vtt.count('-->') and rows
    assert all(a < b and (i == 0 or rows[i-1][1] <= a)
               for i, (a, b, _) in enumerate(rows))
    return rows

def companion_for(release, session, fmt):
    provenance = session['assets'][0]['provenance']
    assert all(a['provenance'] == provenance for a in session['assets'])
    companions = [c for c in release['companions']
                  if c['format'] == fmt and c['provenance'] == provenance]
    assert len(companions) == 1
    return companions[0]

def unique_prefix(rows, pattern):
    text = [x[2] for x in rows]
    hits = [i for i in range(min(85, len(text)))
            if text[i:i+len(pattern)] == pattern]
    assert len(hits) <= 1
    return hits[0] if hits else None

def phase(scene, phase_name, start, end):
    return {'scene': scene, 'phase': phase_name, 'startMs': start, 'endMs': end}

def compact(obj):
    return json.dumps(obj, ensure_ascii=True, separators=(',', ':'))

# The reviewed shared relaxation captions group several neighboring body
# areas into a single narration event. Use the event's actual start, not
# interpolated word times or a linear head-to-toe sweep. The repeated
# sequence is independently verified in every exact recording below.
RELAXATION_AREAS = {
    'audio-0.3.0': [(0, 'overview'), (2, 'face'), (3, 'jaw-neck'),
                    (4, 'shoulders'), (5, 'arms'), (6, 'chest'),
                    (7, 'abdomen-back'), (8, 'hips-thighs'),
                    (9, 'lower-legs-feet'), (10, 'overview'),
                    (12, 'face'), (13, 'shoulders'), (14, 'overview')],
    'audio-0.2.0': [(0, 'overview'), (5, 'face'), (7, 'jaw-neck'),
                    (9, 'shoulders'), (11, 'arms'), (13, 'chest'),
                    (15, 'abdomen-back'), (17, 'hips-thighs'),
                    (19, 'lower-legs-feet'), (21, 'overview')],
    'audio-0.1.0-a6-20261111': [(0, 'overview'), (5, 'face'), (7, 'jaw-neck'),
                    (9, 'shoulders'), (11, 'arms'), (13, 'chest'),
                    (15, 'abdomen-back'), (17, 'hips-thighs'),
                    (19, 'lower-legs-feet'), (21, 'overview')],
}

def relaxation_phases(tag, rows, start, end):
    stages = RELAXATION_AREAS[tag]
    assert start + stages[-1][0] < end
    return [phase('relaxation', 'relax-' + area, rows[start + offset][0],
                  rows[start + stages[i+1][0]][0] if i+1 < len(stages)
                  else rows[end][0])
            for i, (offset, area) in enumerate(stages)]

def project(archive):
    site = exact_json(archive / 'site-build-receipt.json', SITE_SHA)
    catalog = exact_json(archive / 'catalog.json', CAT_SHA)
    assert site['catalog_sha256'] == CAT_SHA and site['published_session_count'] == 178
    assert digest((ROOT / 'assets/catalog/catalog.json').read_bytes()) == CAT_SHA
    legacy = exact_json(LEGACY, LEGACY_SHA)
    templates, sessions, records = [], [], []
    for release in catalog['releases']:
        tag = release['tag']
        manifest = release['publication_manifest_sha256']
        assert any(r['tag'] == tag and r['publication_manifest_sha256'] == manifest
                   for r in site['published_releases'])
        template_session = release['preparations'][0]['sessions'][0]
        tc = companion_for(release, template_session, 'vtt')
        example = caption_rows(archive, tc)
        # Explicitly reviewed complete stage sequences independently from
        # each edition's Preparation Learning captions. The older releases
        # count during relaxation; only the newer rendering separates count.
        assert prefix_is(example[4][2], 31, '1376691a68a9d2d40c8066e1444e1bb334e0779e9b57ab8cb81ccec2495b7677')
        assert prefix_is(example[5][2], 35, '53b4327d5231a3aa54d3472d8b47593fb7ed7dd49a87944b325facfded6ccdea')
        assert prefix_is(example[6][2], 21, 'd61b1c695c286c50cf33be65940b32b9338a23904764c81a1081ce616b48f21e')
        assert prefix_is(example[7][2], 42, 'f063f38f8375533b9d4529974d00725351e0a30f703e03d702b448bae86df808')
        assert prefix_is(example[8][2], 25, 'ca63776635cc9a198674c46cb4e6d05e1ae70f48608539169513fb273b4d174d')
        entry = next(i for i, t in enumerate(example) if
                     prefix_is(t[2], 22, 'ff30ca22becd476f11ff8a298af835ca351944e8918e7484a30d57cdfafdffc0') or
                     prefix_is(t[2], 25, 'c9708f441259d1b8546b6d18adba888dd4e2794dbd31396a8b4886d603055cb3'))
        final = next(i for i, t in enumerate(example) if
                     prefix_is(t[2], 33, 'cd5d0133c6f1e21aa20edcad7d9cf8468a480584bdca66893d2d0bedd66aac9b'))
        ranges = [('settle', 4, 4), ('open', 5, 5), ('place', 6, 6),
                  ('close', 7, 7), ('relaxation', 8, entry-1),
                  ('focusTen', entry, final)]
        patterns = {key: [x[2] for x in example[a:b+1]] for key, a, b in ranges}
        templates.append({'tag': tag, 'captionAssetId': tc['asset_id'],
                          'captionSha256': tc['sha256'],
                          'stagePatterns': {key: {'count': len(value),
                              'normalizedSequenceSha256': digest(compact(value).encode())}
                              for key, value in patterns.items()}})
        for item in release['preparations'] + release['functions']:
            for session in item['sessions']:
                c = companion_for(release, session, 'vtt')
                technical = companion_for(release, session, 'json')
                assert all(a['provenance']['technical_receipt_sha256'] == technical['sha256']
                           for a in session['assets'])
                rows = caption_rows(archive, c)
                starts = {key: unique_prefix(rows, value) for key, value in patterns.items()}
                special = tag == 'audio-0.3.0' and item.get('function_id') == 'OCF-EXP-007'
                assert all(v is not None if k != 'focusTen' or not special else v is None
                           for k, v in starts.items())
                assert starts['settle'] < starts['open'] < starts['place'] < starts['close'] < starts['relaxation']
                # Settle has an explicit wait; the box opening and placement
                # phases include their narrated processing waits. Closing
                # ends at its last actual caption (attention turns away).
                cues = [
                    phase('settle', 'settle', rows[starts['settle']][0], rows[starts['open']][0]),
                    phase('conversionBox', 'open', rows[starts['open']][0], rows[starts['place']][0]),
                    phase('conversionBox', 'place', rows[starts['place']][0], rows[starts['close']][0]),
                    phase('conversionBox', 'close', rows[starts['close']][0], rows[starts['close']][1]),
                ]
                if special:
                    # This actual recording adds the resonant tuning and ball
                    # before its independent Focus Ten count; these explicit
                    # caption boundaries have been separately reviewed.
                    assert c['sha256'] == legacy['captionVttSha256'] and technical['sha256'] == legacy['technicalReceiptSha256']
                    assert prefix_is(rows[26][2], 25, '41811f7b03d427b012ab2b0381186e01e50debc4121139d85e5c1d15975d36dc')
                    assert prefix_is(rows[29][2], 42, '58beb0957841eea233fd0d8cd556c8bc091ed46cc61784b77b4a0de1b7e856c1')
                    assert digest(rows[35][2].encode()) == '8756954d6da33fc52764277bb8acc0db72e3db45b8362323492a67896ab207a1'
                    assert prefix_is(rows[36][2], 37, '83541e70db0b76f64f9707cbffb345dffb982e8afe00db339dd43477015df460')
                    assert prefix_is(rows[38][2], 22, '57aa7f8a35bba22443c9878fa91a0abef13e42a61034d84ee416330ff1483400')
                    assert prefix_is(rows[119][2], 22, 'ff30ca22becd476f11ff8a298af835ca351944e8918e7484a30d57cdfafdffc0')
                    assert prefix_is(rows[130][2], 25, 'c9708f441259d1b8546b6d18adba888dd4e2794dbd31396a8b4886d603055cb3')
                    assert prefix_is(rows[133][2], 33, 'cd5d0133c6f1e21aa20edcad7d9cf8468a480584bdca66893d2d0bedd66aac9b')
                    assert prefix_is(rows[86][2], 35, '2cc30970f159ac78e0eb6780f707cfae5512be85c1ff8a091dc96f200834b5c8')
                    assert prefix_is(rows[89][2], 25, '8425743dec44d3ad3b89d931308e61453555f95058e1a2d1c542a3152660ff04')
                    assert prefix_is(rows[116][2], 38, 'bb8d5437c3a8ebb49925020bae80525ab3757a55a502f23c35682d28d1921c49')
                    assert prefix_is(rows[118][2], 40, '47d5f7cd0664917d58865a2ebd46baccceccf94a143e4187f1f77257ca6e2ec1')
                    cues.extend([
                        *relaxation_phases(tag, rows, starts['relaxation'], 26),
                        phase('resonantTuning', 'tuning', rows[26][0], rows[36][0]),
                        phase('resonantTuning', 'hold', rows[36][0], rows[39][0]),
                    ])
                    # Preserve the original reviewed Energy Ball action rows.
                    # The explicitly narrated keep/continue options justify
                    # held visuals across the exact adjacent quiet boundaries,
                    # but no holds during unrelated spoken-function gaps.
                    energy = [dict(row) for row in legacy['rows'] if row['scene'] == 'energyBall']
                    assert energy[5]['phase'] == 'optional-withdraw' and energy[5]['endMs'] == rows[85][1]
                    assert energy[6]['phase'] == 'optional-expand' and energy[6]['endMs'] == rows[88][1]
                    assert energy[7]['phase'] == 'circulate' and energy[7]['startMs'] == rows[90][0] and energy[7]['endMs'] == rows[118][1]
                    energy[7]['endMs'] = rows[119][0]
                    energy.extend([
                        phase('energyBall', 'optional-withdrawn', rows[85][1], rows[86][0]),
                        phase('energyBall', 'optional-hold', rows[86][0], rows[88][0]),
                        phase('energyBall', 'optional-hold', rows[88][1], rows[90][0]),
                    ])
                    cues.extend(energy)
                    focus_start, arrival, focus_last = 119, 130, 133
                else:
                    focus_start = starts['focusTen']
                    focus_last = focus_start + len(patterns['focusTen']) - 1
                    arrival = next(i for i in range(focus_start, focus_last+1)
                                   if prefix_is(rows[i][2], 25, 'c9708f441259d1b8546b6d18adba888dd4e2794dbd31396a8b4886d603055cb3'))
                    cues.extend(relaxation_phases(tag, rows, starts['relaxation'], focus_start))
                if focus_start < arrival:
                    cues.append(phase('focusTen', 'entry', rows[focus_start][0], rows[arrival][0]))
                # The final caption explicitly invites rest. Hold at arrival
                # until the next actual caption, without rendering an unknown
                # stage during subsequent spoken function content.
                cues.append(phase('focusTen', 'hold', rows[arrival][0], rows[focus_last+1][0]))
                cues.sort(key=lambda row: row['startMs'])
                assets = [[a['asset_id'], a['sha256'], round(a['duration_seconds']*1000)]
                          for a in sorted(session['assets'], key=lambda a:a['format'])]
                assert {a['format'] for a in session['assets']} == {'mp3','flac'}
                assert all(0 <= q['startMs'] < q['endMs'] <= min(a[2] for a in assets)
                           and (i == 0 or cues[i-1]['endMs'] <= q['startMs'])
                           for i, q in enumerate(cues))
                sessions.append({'tag': tag, 'functionId': item.get('function_id'),
                                 'assets': assets, 'publicationManifestSha256': manifest,
                                 'captionAssetId': c['asset_id'], 'captionSha256': c['sha256'],
                                 'technicalReceiptSha256': technical['sha256'], 'captionEventCount': len(rows),
                                 'reviewedPreparationStartRows': starts, 'focusArrivalRow': arrival,
                                 'specialEnergyBallReview': special, 'cues': cues})
                records.append({'assets': assets, 'manifest': manifest, 'cues': cues})
    assert len(sessions) == len(records) == 178
    assert len({a[0] for s in sessions for a in s['assets']}) == 356
    receipt = {
        'schema': 1, 'catalogSha256': CAT_SHA, 'siteBuildReceiptSha256': SITE_SHA,
        'priorEnergyBallReceiptSha256': LEGACY_SHA,
        'reviewMethod': 'Exact local caption SHA and shared full-caption sequence match from each edition; explicit semantic stage windows measured per recording, with narrated wait/hold boundaries. Relaxation body-area groups start at independently verified caption boundaries; no inferred word-level timing, unrelated scenes or narration text retained.',
        'templates': templates, 'sessions': sessions,
    }
    raw = (json.dumps(receipt, ensure_ascii=True, indent=2)+'\n').encode()
    lines = [
        '// SPDX-License-Identifier: Apache-2.0',
        '// Generated from exact reviewed local OCF public captions by',
        '// tools/review_recording_preparation_cues.py. No narration text or audio.',
        f"const reviewedPreparationCueReceiptSha = '{digest(raw)}';",
        'const List<String> reviewedPreparationCueRecords = [',
        *(f"  r'''{compact(row)}'''," for row in records),
        '];', '',
    ]
    return raw, '\n'.join(lines).encode()

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('archive', type=Path)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    receipt, dart = project(args.archive)
    for path, data in ((RECEIPT, receipt), (DART, dart)):
        if args.check:
            assert path.read_bytes() == data, f'{path.name} differs from reviewed source'
        else:
            path.write_bytes(data)
    print('Verified 178 sessions, 356 exact encoding identities; no audio fetched.')
