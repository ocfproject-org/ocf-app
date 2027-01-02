#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Bounded, source-relative compiler witness from owned native tvOS build logs.

Only recognized single-line compiler diagnostics, never arbitrary log tails,
command invocations, source excerpts, private paths, or runner environments.
This records a failed command's evidence; it does not admit or retry a build.
"""
import argparse
import json
from pathlib import Path, PurePosixPath
import re
import sys

LOG_NAMES = tuple(f'{kind}-{sdk}.txt' for sdk in ('appletvos', 'appletvsimulator')
                  for kind in ('configure', 'native', 'xcode-build')) + ('xcode-remote-results.txt',)
LINE_LIMIT = 16_384
MESSAGE_LIMIT = 600
LIMITS = {'error': 64, 'warning': 24}
ANSI = re.compile(r'\x1b\[[0-?]*[ -/]*[@-~]')
LOCATION = re.compile(r'^\s*(?P<file>[^\r\n]+?):(?P<line>[1-9]\d{0,6}):(?:(?P<column>[1-9]\d{0,6}):)?\s*'
                      r'(?P<severity>fatal error|error|warning):\s*(?P<message>.*)$', re.I)
GENERAL = re.compile(r'^\s*(?P<severity>fatal error|error|warning):\s*(?P<message>.*)$', re.I)
SENSITIVE = re.compile(r'(?i)\b(?:authorization|password|passwd|token|secret|api[_-]?key|credential|cookie|private[_-]?key)\s*[:=]'
                       r'|\bBearer\s+\S+|\b(?:gh[pousr]_|github_pat_|AKIA)[A-Za-z0-9_-]{8,}'
                       r'|\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+')
URL = re.compile(r'(?i)\b(?:https?|file|ssh|ftp)://[^\s\'"<>]+')
EMAIL = re.compile(r'\b[^\s<>\'"@]+@[^\s<>\'"@]+\.[A-Za-z]{2,}\b')
QUOTED_PATH = re.compile(r'(?P<q>[\'\"])(?:/|[A-Za-z]:[\\/])[^\'\"\n]*(?P=q)')
ABS_PATH = re.compile(r'(?<![\w])(?:[A-Za-z]:[\\/]|/)[^\s\'"<>()\[\]{},;]+')


def source_location(raw, root):
    # Admit only lexical paths in this checkout's native or tvOS product source.
    # Never resolve or inspect arbitrary logged paths; external paths are opaque.
    path = PurePosixPath(raw.strip().strip('"\''))
    if path.is_absolute():
        try:
            path = path.relative_to(root)
        except ValueError:
            return '<external-source>'
    if ('..' in path.parts or len(path.parts) < 2 or len(path.as_posix()) > 220 or
            not (path.parts[:2] == ('tvos', 'product') or path.parts[0] == 'native') or
            path.suffix not in {'.swift', '.h', '.hpp', '.c', '.cc', '.cpp', '.m', '.mm', '.metal'} or
            not re.fullmatch(r'[A-Za-z0-9_. /+-]+', path.as_posix())):
        return '<external-source>'
    return path.as_posix()


def sanitize(message):
    if SENSITIVE.search(message):
        return '<redacted sensitive diagnostic>'
    message = URL.sub('<redacted-url>', message)
    message = EMAIL.sub('<redacted-email>', message)
    message = QUOTED_PATH.sub('<redacted-path>', message)
    absolute = ABS_PATH.search(message)
    if absolute is not None:
        message = message[:absolute.start()] + '<redacted-path-and-following-text>'
    message = ''.join(c if c.isprintable() or c == ' ' else ' ' for c in message).strip()
    if len(message) > MESSAGE_LIMIT:
        message = message[:MESSAGE_LIMIT-1] + '…'
    return message


def diagnostic(line, root, log):
    line = ANSI.sub('', line)
    match = LOCATION.fullmatch(line)
    if match is not None:
        # Exclude command/trace lines with cosmetic ':line: error:' text.
        raw_file = match['file'].strip().strip('\"\'')
        if not re.fullmatch(r'(?:/|[A-Za-z]:[\\/]|(?:\.\.?/)?[A-Za-z0-9_.-])[^\r\n]*\.(?:swift|h|hpp|c|cc|cpp|m|mm|metal)', raw_file):
            return None
        if not raw_file.startswith(('/', './', '../')) and not re.match(r'^[A-Za-z]:[\\/]', raw_file) and ' ' in raw_file:
            return None
        row = {'file': source_location(raw_file, root), 'line': int(match['line'])}
        if match['column'] is not None:
            row['column'] = int(match['column'])
    else:
        match = GENERAL.fullmatch(line)
        if match is None:
            return None
        row = {}
    severity = 'warning' if match['severity'].lower() == 'warning' else 'error'
    row.update(log=log, severity=severity, message=sanitize(match['message']))
    return row


def lines(path):
    # Scan all lines, including early errors lost by a tail. Skip oversized
    # physical lines in bounded chunks rather than retaining raw command output.
    with path.open('rb') as f:
        while chunk := f.readline(LINE_LIMIT + 1):
            if len(chunk) > LINE_LIMIT:
                while chunk and not chunk.endswith(b'\n'):
                    chunk = f.readline(LINE_LIMIT + 1)
                continue
            yield chunk.decode('utf-8', errors='replace').rstrip('\r\n')


def collect(root, evidence, exit_status):
    if type(exit_status) is not int or not 1 <= exit_status <= 255:
        raise ValueError('failure exit status required')
    root = PurePosixPath(Path(root).absolute().as_posix())
    evidence = Path(evidence)
    if evidence.is_symlink() or not evidence.is_dir():
        raise ValueError('owned evidence directory required')
    buckets = {severity: [] for severity in LIMITS}
    seen = {severity: set() for severity in LIMITS}
    totals = {severity: 0 for severity in LIMITS}
    scanned = []
    for name in LOG_NAMES:
        path = evidence / name
        if path.is_symlink() or not path.is_file():
            continue
        scanned.append(name)
        for line in lines(path):
            row = diagnostic(line, root, name)
            if row is None:
                continue
            severity = row['severity']; totals[severity] += 1
            key = json.dumps(row, sort_keys=True)
            if key not in seen[severity] and len(buckets[severity]) < LIMITS[severity]:
                seen[severity].add(key)
                buckets[severity].append(row)
    return {'schema': 1, 'scope': 'native-compiler-diagnostics-only', 'build_exit': exit_status,
            'logs_scanned': scanned, 'observed': totals,
            'omitted_or_duplicate': {k: totals[k]-len(buckets[k]) for k in LIMITS},
            'diagnostics': buckets['error'] + buckets['warning']}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, required=True)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--exit-status', type=int, required=True)
    args = parser.parse_args()
    receipt = collect(args.root, args.evidence, args.exit_status)
    target = args.evidence / 'compiler-diagnostics.json'
    # The runner owns the evidence directory. Never follow a symlink or replace
    # an earlier failure receipt with later output.
    with target.open('x', encoding='utf-8') as f:
        json.dump(receipt, f, ensure_ascii=True, indent=2, sort_keys=True)
        f.write('\n')
    print(f"Native build exit {receipt['build_exit']}; retained {len(receipt['diagnostics'])} bounded compiler diagnostics "
          f"(observed errors={receipt['observed']['error']}, warnings={receipt['observed']['warning']}).")


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError):
        # No arbitrary exception text/path is emitted to the hosted artifact.
        sys.exit('Bounded compiler diagnostic receipt could not be written.')
