// SPDX-License-Identifier: Apache-2.0
// Compile a verified website draft into the ephemeral locale preview asset.
const {readFileSync, writeFileSync} = require('node:fs');
const {createHash} = require('node:crypto');
const pin = require('./practice_affirmation_preview_pin.json');

const [sourcePath, englishPath, draftPath, locale, output] = process.argv.slice(2);
if (!sourcePath || !englishPath || !draftPath || !output || !['es', 'pt-BR'].includes(locale)) {
  throw new Error('Provide canonical website JS, English catalog, locale draft, es or pt-BR, and output.');
}

const source = readFileSync(sourcePath);
const sourceSha256 = createHash('sha256').update(source).digest('hex');
const sourceGitBlob = createHash('sha1').update('blob ' + source.length + '\0').update(source).digest('hex');
const english = JSON.parse(readFileSync(englishPath, 'utf8'));
const draftBytes = readFileSync(draftPath);
const translationSha256 = createHash('sha256').update(draftBytes).digest('hex');
const draft = JSON.parse(draftBytes);

if (english.schema !== 1 || english.sourceSha256 !== sourceSha256 ||
    draft.schema !== 1 || draft.locale !== locale ||
    draft.status !== 'draft-not-enabled' || draft.sourceGitBlob !== sourceGitBlob) {
  throw new Error('Affirmation locale inputs do not share the same canonical source snapshot.');
}
if (pin.schema !== 1 || sourceSha256 !== pin.englishSha256 ||
    translationSha256 !== pin.translationSha256[locale]) {
  throw new Error('Affirmation locale inputs do not match the pinned preview revision.');
}

const ids = english.lines.map(row => row.id);
if (ids.length !== new Set(ids).size || !draft.entries ||
    Array.isArray(draft.entries) || Object.keys(draft.entries).length !== ids.length) {
  throw new Error('Affirmation locale coverage is incomplete.');
}
const entries = Object.create(null);
for (const id of ids) {
  const text = draft.entries[id];
  if (typeof id !== 'string' || !Object.hasOwn(draft.entries, id) ||
      typeof text !== 'string' || !text.trim()) {
    throw new Error('Missing or invalid affirmation translation.');
  }
  entries[id] = text;
}
writeFileSync(output, JSON.stringify({schema: 1, locale, sourceSha256, translationSha256, entries}) + '\n', {flag: 'wx'});
