// SPDX-License-Identifier: Apache-2.0
// Refresh a read-only offline projection from the authoritative OCF site.
const {readFileSync, writeFileSync} = require('node:fs');
const {createHash} = require('node:crypto');
const {resolve} = require('node:path');
const [input, output] = process.argv.slice(2);
if (!input || !output) throw new Error('Provide the website affirmations-data.js and output JSON path.');
const {categories, lines} = require(resolve(input));
const ids = new Set();
for (const row of lines) {
  if (!row || typeof row.id !== 'string' || ids.has(row.id) ||
      !Object.hasOwn(categories, row.category) || !row.text?.trim()) {
    throw new Error('Invalid or duplicate affirmation in website catalog.');
  }
  ids.add(row.id);
}
const sourceSha256 = createHash('sha256').update(readFileSync(input)).digest('hex');
writeFileSync(output, JSON.stringify({schema: 1, sourceSha256, categories, lines}) + '\n');
