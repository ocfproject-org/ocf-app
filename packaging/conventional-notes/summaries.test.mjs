// SPDX-License-Identifier: Apache-2.0
import { execFileSync } from 'node:child_process';
import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import assert from 'node:assert/strict';
import test from 'node:test';
import { commitSummaries } from './summaries.mjs';

test('exact range, Angular groups, curated precedence and no bodies', () => {
  const root = mkdtempSync(join(tmpdir(), 'ocf-notes-fixture-'));
  const git = (...args) => execFileSync('git', ['-C', root, ...args], { encoding: 'utf8' }).trim();
  const commit = (subject) => {
    git('commit', '-q', '--allow-empty', '-m', subject, '-m', 'Private body must never be exposed.');
    return git('rev-parse', 'HEAD');
  };
  try {
    git('init', '-q');
    git('config', 'user.name', 'Test');
    git('config', 'user.email', 'fixture@example.test');
    const start = commit('feat(app): exclude earlier capability');
    commit('ci(release): skip internal job');
    const feature = commit('feat(library): show saved recordings');
    commit('fix(app): include https://example.test only in a private log');
    mkdirSync(join(root, 'release-notes/fragments'), { recursive: true });
    writeFileSync(join(root, 'release-notes/fragments/fix-a.txt'), 'A written note wins.\n');
    git('add', 'release-notes/fragments');
    commit('fix(app): curated title cannot duplicate written fragment');
    const bug = commit('fix(player): restore playback after pause');
    commit('fix(player): restore playback after pause');
    assert.deepEqual(commitSummaries(root, start, bug), [
      { kind: 'fix', commit: bug, text: 'restore playback after pause' },
      { kind: 'feature', commit: feature, text: 'show saved recordings' },
    ]);
    assert.equal(commitSummaries(root, start, git('rev-parse', 'HEAD')).length, 2);
    assert.throws(() => commitSummaries(root, 'main', bug), /full commit IDs/);
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});
