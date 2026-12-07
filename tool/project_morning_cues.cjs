// SPDX-License-Identifier: Apache-2.0
// Project the same reviewed public inputs used by the website's cue picker.
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const [learningPath, modelPath, output] = process.argv.slice(2);
if (!output) throw Error('Usage: project_morning_cues.cjs learning.json morning-state.js output.json');
const digest = file => crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex');
const learning = JSON.parse(fs.readFileSync(learningPath, 'utf8'));
const model = require(path.resolve(modelPath));
if (learning.schema !== 1 || !learning.subjects) throw Error('Unexpected website guide index');
const subjects = {};
for (const [id, row] of Object.entries(learning.subjects)) {
  if (!/^OCF-[A-Z]{3}-\d{3}$/.test(id) || !model.commands(row.guide).length) continue;
  subjects[id] = {title: row.title, guide: row.guide};
}
const originals = Object.entries(model.historical).map(([command, entry]) => ({
  command, title: entry.title, text: entry.text, evidence: entry.evidenceLabel,
}));
if (!Object.keys(subjects).length || !originals.length) throw Error('Both reviewed catalogs are required');
fs.writeFileSync(output, JSON.stringify({
  schema: 1,
  sources: {learningSha256: digest(learningPath), morningStateSha256: digest(modelPath)},
  subjects, originals,
}) + '\n');
console.log(Object.keys(subjects).length + ' OCF functions; ' + originals.length + ' original Human Plus cues');
