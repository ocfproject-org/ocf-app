#!/usr/bin/env python3
"""Dormant receipt-shape proposal; NEVER an iOS/runtime admission verifier.

The caller must independently authenticate artifact/run/source and exact
manifest/build identity. Synthetic tests do not create native evidence.
"""
import re

PRESETS = 552
TEXTURES = 67
CORE_SIZE = 69
SHARDS = 8
PCM_CALLS = 8
PRESET_SHA = '4479bbd10e4f4a005d636f7b0ed26004042541a62a925ca97e12ff13765b688d'
TEXTURE_SHA = '38e93612f79a313830480d7458d8eb065d2b67992211a5dd0c92ef87b8607f6a'


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def order(shard):
    require(type(shard) is int and 0 <= shard < SHARDS, 'invalid shard')
    start = shard * CORE_SIZE
    return list(range(max(0, start - 1), start + CORE_SIZE))


def integer(value):
    return type(value) is int and value >= 0


def hex_digest(value, length):
    return isinstance(value, str) and re.fullmatch('[0-9a-f]{%d}' % length, value) is not None


def validate_shape(receipts, *, source, manifest_sha, candidate_sha, environment):
    """Check proposed receipt completeness, NOT provenance or native truth.

    `manifest_sha` is independently derived from pinned archive's exact ordered
    native names; `candidate_sha` is exact tested build identity. Environment
    is an independently verified single SDK/architecture/toolchain identity.
    Neither caller-supplied identities nor shape checks authenticate a receipt.
    """
    require(hex_digest(source, 40), 'source identity')
    require(hex_digest(manifest_sha, 64) and hex_digest(candidate_sha, 64), 'artifact identity')
    require(hex_digest(environment, 64), 'environment identity')
    require(type(receipts) is list and len(receipts) == SHARDS, 'exact eight shards required')
    seen_ids = set()
    core = []
    all_visits = []
    for index, receipt in enumerate(receipts):
        require(type(receipt) is dict and set(receipt) == {
            'schema', 'source', 'manifestSha', 'candidateSha', 'environmentSha',
            'presetPackSha', 'texturePackSha', 'presets', 'textures', 'shard',
            'sessionId', 'driverExit', 'terminalResponse', 'ordinals'}, 'receipt fields')
        require(type(receipt['schema']) is int and receipt['schema'] == 1, 'schema')
        require((receipt['source'], receipt['manifestSha'], receipt['candidateSha'], receipt['environmentSha']) ==
                (source, manifest_sha, candidate_sha, environment), 'identity drift')
        require((receipt['presetPackSha'], receipt['texturePackSha'], receipt['presets'], receipt['textures']) ==
                (PRESET_SHA, TEXTURE_SHA, PRESETS, TEXTURES), 'pack drift')
        require(type(receipt['shard']) is int and receipt['shard'] == index, 'shard order')
        require(type(receipt['driverExit']) is int and receipt['driverExit'] == 0 and
                receipt['terminalResponse'] is True, 'no successful actual terminal response')
        session = receipt['sessionId']
        require(hex_digest(session, 64) and session not in seen_ids, 'session identity reused')
        seen_ids.add(session)
        rows = receipt['ordinals']
        ordinals = order(index)
        require(type(rows) is list and len(rows) == len(ordinals), 'missing/extra ordinal')
        previous = None
        texture_id = None
        for ordinal, row in zip(ordinals, rows):
            require(type(row) is dict and set(row) == {'ordinal', 'selected', 'selectionState',
                'nativeOrdinal', 'textureId', 'width', 'height', 'pixelHash', 'failed',
                'beforeSequence', 'selectedSequence', 'frameSequence', 'beforePCM', 'framePCM',
                'pcmCallsCompleted'}, 'ordinal fields')
            require(type(row['ordinal']) is int and row['ordinal'] == ordinal and
                    type(row['nativeOrdinal']) is int and row['nativeOrdinal'] == ordinal,
                    'exact canonical order')
            require(row['selected'] is True and row['selectionState'] == 'accepted' and
                    row['failed'] is False, 'native selection/frame rejection')
            require((row['width'], row['height']) == (160, 128) and hex_digest(row['pixelHash'], 16),
                    'published frame witness')
            require(type(row['pcmCallsCompleted']) is int and row['pcmCallsCompleted'] == PCM_CALLS,
                    'exact eight real PCM calls')
            require(all(integer(row[k]) for k in ('textureId', 'beforeSequence', 'selectedSequence',
                        'frameSequence', 'beforePCM', 'framePCM')), 'invalid native counters')
            require(row['frameSequence'] > max(row['beforeSequence'], row['selectedSequence']) and
                    row['framePCM'] > row['beforePCM'], 'no new published native frame/PCM')
            if previous is not None:
                require(row['textureId'] == texture_id and row['beforeSequence'] >= previous['frameSequence'] and
                        row['beforePCM'] >= previous['framePCM'], 'same renderer/counter continuity within shard')
            previous = row
            texture_id = row['textureId']
        all_visits.extend(ordinals)
        core.extend(ordinals[1:] if index else ordinals)
    require(core == list(range(PRESETS)), 'core coverage')
    require(len(all_visits) == PRESETS + SHARDS - 1, 'boundary overlap multiplicity')
    return {'shapeComplete': True, 'uniqueOrdinals': PRESETS, 'ordinalVisits': len(all_visits),
            'boundaryRevisits': SHARDS - 1, 'rendererSessions': SHARDS,
            'continuousRendererProved': False, 'runtimeQualified': False}
