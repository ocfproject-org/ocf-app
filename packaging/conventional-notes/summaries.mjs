// SPDX-License-Identifier: Apache-2.0
import { execFileSync } from 'node:child_process';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import createAngularPreset from 'conventional-changelog-angular';
import { CommitParser } from 'conventional-commits-parser';

const { parser: options } = await createAngularPreset();
const parser = new CommitParser(options);
const sha = /^[0-9a-f]{40}$/;
const fragmentRoot = 'release-notes/fragments/';
const groupFor = { feat: 'feature', fix: 'fix', perf: 'fix' };

function git(root, ...args) {
  return execFileSync('git', ['--no-replace-objects', '-C', root, ...args], {
    encoding: 'utf8',
    maxBuffer: 8 * 1024 * 1024,
  }).trimEnd();
}

// Markdown escaping and publication-specific copy checks remain in the app
// release renderer. This filter also keeps issue references, links, controls
// and routine internal-only commits out of the fallback list.
function acceptable(subject) {
  return subject && subject.length <= 160 && subject.trim() === subject &&
    !/[\p{C}\u2028\u2029]/u.test(subject) &&
    !/(?:\b\w+:\/\/|\bwww\.|[@<>]|(?:^|\s)#\d+\b|\b(?:token|credential|password|secret|private key)\b)/iu.test(subject);
}

export function commitSummaries(root, previous, source) {
  if (!sha.test(previous) || !sha.test(source)) {
    throw new Error('Release endpoints must be full commit IDs');
  }
  const ancestry = git(root, 'rev-list', '--first-parent', source).split('\n');
  const stop = ancestry.indexOf(previous);
  if (stop === -1) throw new Error('Previous release is not a first-parent ancestor');
  const unique = new Set();
  const result = [];
  for (const [index, commit] of ancestry.slice(0, stop).entries()) {
    const parent = ancestry[index + 1];
    if (git(root, 'diff', '--no-ext-diff', '--no-renames', '--name-only',
      '--diff-filter=A', parent, commit, '--', fragmentRoot)) continue;
    // Deliberately parse a single first-parent subject, never the message body.
    const parsed = parser.parse(git(root, 'show', '-s', '--format=%s', commit));
    const kind = Object.hasOwn(groupFor, parsed.type) ? groupFor[parsed.type] : null;
    if (!kind || !acceptable(parsed.subject)) continue;
    const key = JSON.stringify([kind, parsed.subject]);
    if (unique.has(key)) continue;
    unique.add(key);
    result.push({ kind, commit, text: parsed.subject });
  }
  return result;
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  const [root, previous, source] = process.argv.slice(2);
  process.stdout.write(JSON.stringify(commitSummaries(root, previous, source)) + '\n');
}
