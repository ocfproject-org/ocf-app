#!/usr/bin/env python3
"""Pure append-only allocation policy; no live credentials or remote writer.

The storage adapter must prove atomic create, immutable refs and trusted writer
before a future workflow can admit a reservation. This module alone does not
establish those capabilities or enable signing.
"""
import hashlib
import json
import re
from dataclasses import dataclass

SHA = re.compile(r'[0-9a-f]{40}\Z')
DIGEST = re.compile(r'[0-9a-f]{64}\Z')
PLATFORMS = {'IOS', 'MAC_OS'}
AUDIENCES = {'INTERNAL_ONLY', 'APP_STORE_ELIGIBLE'}
TERMINAL = {'PROCESSED', 'BURNED_NOT_SENT'}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(',', ':'), ensure_ascii=True).encode()).hexdigest()


@dataclass(frozen=True)
class Train:
    app: str
    bundle: str
    team: str
    platform: str
    version: str

    def validate(self):
        require(re.fullmatch(r'[0-9]+', self.app) and self.bundle == 'org.ocfproject.ocf' and self.team == 'B4N594FPL6', 'Wrong production identity')
        require(self.platform in PLATFORMS and re.fullmatch(r'[0-9]+\.[0-9]+\.[0-9]+', self.version), 'Wrong release train')
        return self

    def key(self):
        return digest(vars(self.validate()))


@dataclass(frozen=True)
class Policy:
    train: Train
    epoch: str
    baseline_max: int
    baseline_receipt: str
    baseline_builds: tuple
    exclusive: bool
    standing_active: bool
    storage_verified: bool

    def validate(self):
        self.train.validate()
        require(DIGEST.fullmatch(self.epoch) and DIGEST.fullmatch(self.baseline_receipt), 'Invalid immutable policy/baseline receipt')
        require(type(self.baseline_max) is int and self.baseline_max >= 0, 'Invalid baseline allocation')
        require(isinstance(self.baseline_builds, tuple) and all(type(n) is int and 0<n<=self.baseline_max for n in self.baseline_builds) and len(set(self.baseline_builds))==len(self.baseline_builds),'Invalid authoritative completed build baseline')
        require(self.exclusive is True and self.standing_active is True and self.storage_verified is True, 'No verified standing exclusive-writer policy and immutable storage')
        return self


def check_record(row, policy):
    require(isinstance(row, dict), 'Malformed ledger row')
    required = {'train', 'epoch', 'build', 'event', 'source', 'workflow', 'run', 'attempt', 'audience', 'release_receipt', 'ci_receipt', 'prior', 'package', 'witness', 'writer_workflow', 'writer_run'}
    require(set(row) == required, 'Unexpected ledger fields')
    require(row['train'] == policy.train.key() and row['epoch'] == policy.epoch, 'Ledger scope or epoch changed')
    require(type(row['build']) is int and row['build'] > policy.baseline_max, 'Invalid monotone build')
    require(SHA.fullmatch(row['source']) and SHA.fullmatch(row['workflow']) and SHA.fullmatch(row['writer_workflow']) and type(row['writer_run']) is int and row['writer_run']>0, 'Invalid source/workflow/writer')
    require(type(row['run']) is int and row['run'] > 0 and type(row['attempt']) is int and row['attempt'] == 1, 'No rerun uploader')
    require(row['audience'] in AUDIENCES and DIGEST.fullmatch(row['release_receipt']) and DIGEST.fullmatch(row['ci_receipt']), 'Missing candidate evidence')
    require(row['event'] in {'RESERVED', 'UPLOAD_INTENT', 'ACCEPTED_PROCESSING', 'PROCESSED', 'BURNED_NOT_SENT', 'UNKNOWN'}, 'Unknown ledger event')
    require(row['prior'] is None or DIGEST.fullmatch(row['prior']), 'Invalid prior hash')
    require(row['package'] is None or DIGEST.fullmatch(row['package']), 'Invalid verified package digest')
    require(row['witness'] is None or DIGEST.fullmatch(row['witness']), 'Invalid independent witness digest')


def validate_history(policy, rows):
    policy.validate()
    require(isinstance(rows, list), 'No complete ledger history')
    last = None
    previous_max = policy.baseline_max
    by_build = {}
    for row in rows:
        check_record(row, policy)
        require(row['prior'] == (digest(last) if last is not None else None), 'Ledger hash chain missing, reordered or edited')
        event, number = row['event'], row['build']
        if event == 'RESERVED':
            require(last is None or last['event'] in TERMINAL, 'Another allocation or unknown result blocks this train')
            require(number > previous_max and row['package'] is None and row['witness'] is None, 'Non-monotone or malformed allocation')
            require(row['writer_workflow']==row['workflow'] and row['writer_run']==row['run'],'Reservation writer must be original run')
            previous_max = number
        else:
            require(last is not None and number == last['build'], 'Missing allocation')
            for name in ('train','epoch','build','source','workflow','run','attempt','audience','release_receipt','ci_receipt'):
                require(row[name] == last[name], 'Reservation binding changed')
            allowed = {'RESERVED': {'UPLOAD_INTENT','BURNED_NOT_SENT','UNKNOWN'}, 'UPLOAD_INTENT': {'ACCEPTED_PROCESSING','PROCESSED','UNKNOWN','BURNED_NOT_SENT'}, 'ACCEPTED_PROCESSING': {'PROCESSED','UNKNOWN'}, 'UNKNOWN': {'PROCESSED','BURNED_NOT_SENT'}}
            require(event in allowed.get(last['event'], set()), 'Invalid or duplicate transition')
            if event == 'UPLOAD_INTENT':
                require(row['writer_workflow']==row['workflow'] and row['writer_run']==row['run'],'Intent writer must be original run')
                # Intent may be conservatively committed before signer starts.
                require(row['package'] is None and row['witness'] is None, 'Unexpected intent payload')
            else:
                require(row['witness'] is not None, 'Terminal/unknown transition lacks independently verified witness')
                require(event not in ('PROCESSED','ACCEPTED_PROCESSING') or row['package'] is not None, 'Accepted/processed receipt lacks signed IPA digest')
                require(last['event']!='ACCEPTED_PROCESSING' or event!='PROCESSED' or row['package']==last['package'], 'Processed package differs from previously accepted receipt')
                require(event != 'BURNED_NOT_SENT' or row['package'] is None, 'No-send receipt must not imply accepted package')
        by_build[number] = row
        last = row
    return previous_max, last, by_build


def prepare_reservation(policy, rows, *, source, workflow, run, build, audience, release_receipt, ci_receipt, known_server_builds, pending_state):
    maximum, last, records = validate_history(policy, rows)
    require(last is None or last['event'] in TERMINAL, 'Unresolved allocation blocks new uploads')
    require(isinstance(known_server_builds, list) and all(type(n) is int and n > 0 for n in known_server_builds), 'Unknown completed history')
    # Server builds above bootstrap must be exactly reconciled processed records.
    expected_server=set(policy.baseline_builds)|{n for n,row in records.items() if row['event']=='PROCESSED'}
    require(len(set(known_server_builds))==len(known_server_builds) and set(known_server_builds)==expected_server,'Unexpected or missing server build relative to authoritative baseline and processed receipts')
    require(pending_state in {'AUTHORITATIVE_RECONCILED', 'BOTH_EXACT_SCOPE_MISMATCHES'}, 'Pending API unknown or unreconciled')
    require(type(build) is int and build > max([maximum] + known_server_builds), 'Build already allocated or not monotone')
    require(policy.train.platform == 'IOS' and audience == 'INTERNAL_ONLY', 'This standing authority admits only iOS internal QA')
    row = {'train': policy.train.key(), 'epoch': policy.epoch, 'build': build, 'event': 'RESERVED', 'source': source, 'workflow': workflow, 'run': run, 'attempt': 1, 'audience': audience, 'release_receipt': release_receipt, 'ci_receipt': ci_receipt, 'prior': digest(last) if last is not None else None, 'package': None, 'witness': None, 'writer_workflow':workflow, 'writer_run':run}
    validate_history(policy, rows + [row])
    return row


def transition(policy, rows, event, *, package=None, witness=None, writer_workflow=None, writer_run=None):
    _, last, _ = validate_history(policy, rows)
    require(last is not None and event != 'RESERVED', 'Missing reservation')
    row = dict(last, event=event, prior=digest(last), package=package, witness=witness, writer_workflow=writer_workflow or last['writer_workflow'], writer_run=writer_run or last['writer_run'])
    validate_history(policy, rows + [row])
    return row


def compare_and_append(store, expected_head, row):
    """Only a verified storage adapter may atomically create next immutable record.

    The adapter is responsible for checking identity, protected no-update/delete,
    complete chain and independent readback. Never retry a failed CAS blindly.
    """
    require(store.verified_capabilities() is True, 'Ledger storage not admitted')
    require(store.head_digest() == expected_head, 'Ledger advanced; no write')
    require(store.create_if_absent(expected_head, row) is True, 'Concurrent reservation won; stop')
    require(store.head_digest() == digest(row), 'Independent append readback failed')
    return digest(row)
