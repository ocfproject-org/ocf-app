// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

const fixtures = 'test/fixtures/web-migration';
String fixture(String file) => File('$fixtures/$file.json').readAsStringSync();
JsonObject library() => jsonDecode(fixture('private-library-v5')) as JsonObject;
WebBackup learn(JsonObject value) => WebBackup.parse(jsonEncode(value));
const custom = 'custom:00000000-0000-4000-8000-000000000004';
JsonObject fixtureObject(String file) =>
    jsonDecode(fixture(file)) as JsonObject;
JsonObject unified(JsonObject sections) => {
  'kind': 'ocf-site-backup',
  'schema': 1,
  'sections': sections,
};
JsonObject allSections() => {
  'settings': fixtureObject('site-preferences-v1'),
  'smartPlay': fixtureObject('smart-play-preferences-v1'),
  'library': library(),
};

void main() {
  late Directory sandbox;
  late WebBackupStore store;

  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('ocf-website-fixture-');
    store = WebBackupStore(sandbox);
  });
  tearDown(() async => sandbox.delete(recursive: true));

  test('three exact export shapes remain independently portable', () async {
    final settings = await WebBackup.read(
      File('$fixtures/site-preferences-v1.json'),
    );
    final private = WebBackup.parse(fixture('private-library-v5'));
    final smart = WebBackup.parse(fixture('smart-play-preferences-v1'));
    expect(settings.scope, WebBackupScope.siteSettings);
    expect(private.scope, WebBackupScope.privateLibrary);
    expect(smart.scope, WebBackupScope.smartPlay);
    for (final backup in [smart, private, settings]) {
      final preview = await store.preview(backup);
      expect(preview.counts.added, greaterThan(0));
      await store.apply(preview);
    }
    final data = await WebBackupStore(sandbox).load();
    expect((data['site'] as JsonObject)['theme'], 'black');
    expect((data['site'] as JsonObject)['format'], 'flac');
    expect(data['smart'], smart.payload);
    expect(data['records'], private.payload['records']);
    expect((data['routine'] as List).single['kind'], 'hplus');
    expect((data['custom'] as List).single['text'], 'Café 漢字 🧠 é');
    expect((data['records'] as List).length, 3);
    final repeated = await store.preview(private);
    expect(repeated.counts, (added: 0, duplicates: 6, conflicts: 0));
    expect(await store.apply(repeated), repeated.counts);
  });

  test(
    'exact synthetic browser export imports without transformations',
    () async {
      final text = fixture('site-backup-browser-v1');
      final file = File('${sandbox.path}/site-backup-v1.json');
      await file.writeAsString(text);
      final source = await WebBackup.read(file);
      final preview = await store.preview(source);
      final sections = source.payload['sections'] as JsonObject;
      final saved = sections['library'] as JsonObject;
      expect(preview.counts, (added: 7, duplicates: 0, conflicts: 0));
      await store.apply(preview);
      final state = await store.load();
      expect(state['site'], sections['settings']);
      expect(state['smart'], sections['smartPlay']);
      expect(state['records'], saved['records']);
      expect(state['flags'], saved['flags']);
      expect(state['routine'], saved['routine']);
      final affirmations = saved['affirmations'] as JsonObject;
      expect(state['custom'], affirmations['custom']);
      expect(state['favorites'], affirmations['favorites']);
      expect(
        (state['custom'] as List).single['text'],
        'Synthetic personal café 🌱',
      );
      expect(await file.readAsString(), text);
      expect((await store.preview(source)).counts, (
        added: 0,
        duplicates: 7,
        conflicts: 0,
      ));
    },
  );

  test(
    'one reviewed site backup merges all scopes once and reimports unchanged',
    () async {
      final source = allSections();
      final file = File('${sandbox.path}/site-backup.json');
      await file.writeAsString(jsonEncode(unified(source)));
      final backup = await WebBackup.read(file);
      expect(backup.scope, WebBackupScope.unified);
      final preview = await store.preview(backup);
      expect(preview.counts, (added: 8, duplicates: 0, conflicts: 0));
      expect(preview.sectionCounts, {
        WebBackupScope.siteSettings: (added: 1, duplicates: 0, conflicts: 0),
        WebBackupScope.smartPlay: (added: 1, duplicates: 0, conflicts: 0),
        WebBackupScope.privateLibrary: (added: 6, duplicates: 0, conflicts: 0),
      });
      final installed = File('${sandbox.path}/website-library.json');
      expect(await installed.exists(), isFalse);
      // A later edit to an exposed copy cannot alter the approved payload.
      (preview.backup.payload['sections'] as JsonObject).clear();
      await store.apply(preview);
      final result = await store.load();
      expect(result['site'], source['settings']);
      expect(result['smart'], source['smartPlay']);
      expect(result['records'], (source['library'] as JsonObject)['records']);
      expect((result['custom'] as List).single['text'], 'Café 漢字 🧠 é');
      expect((result['routine'] as List).single['kind'], 'hplus');
      expect((await store.preview(backup)).counts, (
        added: 0,
        duplicates: 8,
        conflicts: 0,
      ));
      expect(await file.readAsString(), jsonEncode(unified(source)));
    },
  );

  test('unified stale review and conflicting settings never replace defaults silently', () async {
    final site = fixtureObject('site-preferences-v1');
    final smart = fixtureObject('smart-play-preferences-v1');
    final incoming = learn(unified(allSections()));
    await store.apply(await store.preview(learn({...site, 'theme': 'light'})));
    await store.apply(await store.preview(learn({...smart, 'default': null})));
    final stale = await store.preview(incoming);
    await store.setBrowseFlag('OCF-BOD-003', 'todo', true);
    await expectLater(store.apply(stale), throwsFormatException);
    expect((await store.load())['records'], isEmpty);
    final safe = await store.preview(incoming);
    expect(safe.counts, (added: 6, duplicates: 0, conflicts: 2));
    await store.apply(safe);
    final preserved = await store.load();
    expect(preserved['site'], {...site, 'theme': 'light'});
    expect(preserved['smart'], {...smart, 'default': null});
    expect(
      preserved['flags'],
      contains(
        allOf(
          containsPair('subject', 'OCF-BOD-003'),
          containsPair('kind', 'todo'),
        ),
      ),
    );
    expect(preserved['records'], library()['records']);
    await store.apply(await store.preview(incoming), replace: true);
    final replaced = await store.load();
    expect(replaced['site'], site);
    expect(replaced['smart'], smart);
    expect(replaced['records'], preserved['records']);
    expect(replaced['flags'], preserved['flags']);
  });

  test('selected subset leaves missing scopes alone and rejects malformed envelopes', () async {
    final sections = allSections();
    final settingsOnly = learn(unified({'settings': sections['settings']}));
    expect(settingsOnly.sections.single.scope, WebBackupScope.siteSettings);
    await store.apply(await store.preview(settingsOnly));
    final before = await store.load();
    final private = library()..['schema'] = 9;
    for (final malformed in [
      unified({}),
      unified({...sections, 'library': private}),
      unified({...sections, 'smartPlay': null}),
      unified({...sections, 'extra': {}}),
      unified({'settings': sections['smartPlay']}),
      unified({
        'library': unified({'library': library()}),
      }),
      {...unified(sections), 'schema': 2},
      {...unified(sections), 'extra': true},
    ]) {
      expect(() => learn(malformed), throwsFormatException);
      expect(await store.load(), before);
    }
    final subset = learn(
      unified({
        'smartPlay': sections['smartPlay'],
        'library': sections['library'],
      }),
    );
    await store.apply(await store.preview(subset));
    expect((await store.load())['site'], before['site']);
  });

  test(
    'one over-capacity section prevents staging or applying the entire import',
    () async {
      final seeded = library();
      seeded['routine'] = [
        for (var index = 0; index < 50; index++)
          {
            'id':
                'feed0000-0000-4000-8000-${index.toString().padLeft(12, '0')}',
            'kind': 'custom',
            'text': 'Synthetic routine $index',
          },
      ];
      await store.apply(await store.preview(learn(seeded)));
      final installed = File('${sandbox.path}/website-library.json');
      final before = await installed.readAsBytes();
      final incoming = learn(unified(allSections()));
      await expectLater(store.preview(incoming), throwsFormatException);
      expect(await installed.readAsBytes(), before);
      expect((await store.load())['site'], isNull);
      expect((await store.load())['smart'], isNull);
    },
  );

  test(
    'combined byte cap differs from standalone and still bounds each section',
    () async {
      final text = jsonEncode(unified(allSections()));
      final old = fixture('private-library-v5');
      const legacyMax = 2 * 1024 * 1024;
      const max = (2048 + 128 + 16) * 1024;
      expect(WebBackup.maxBytes, max);
      final bounded = '$text${' ' * (max - utf8.encode(text).length)}';
      final file = File('${sandbox.path}/combined-limit.json');
      await file.writeAsString(bounded);
      expect((await WebBackup.read(file)).scope, WebBackupScope.unified);
      await file.writeAsString('$bounded ');
      await expectLater(WebBackup.read(file), throwsFormatException);
      expect(
        () => WebBackup.parse(
          '$old${' ' * (legacyMax + 1 - utf8.encode(old).length)}',
        ),
        throwsFormatException,
      );
      final largeSmart = fixtureObject('smart-play-preferences-v1');
      largeSmart['sessions'] = {
        for (var i = 0; i < 1000; i++)
          '${'a' * 110}$i': {'mode': 'standard', 'choices': <String, String>{}},
      };
      // The old standalone native importer allowed larger legacy Smart Play files.
      expect(learn(largeSmart).scope, WebBackupScope.smartPlay);
      expect(
        () => learn(unified({'smartPlay': largeSmart})),
        throwsFormatException,
      );
    },
  );

  test(
    'legacy schemas do not create guessed marks or discard populated scopes',
    () async {
      final current = library();
      await store.apply(await store.preview(learn(current)));
      for (final schema in [1, 2, 3, 4]) {
        final older = <String, Object?>{
          'schema': schema,
          'records': current['records'],
          if (schema >= 2) 'flags': [],
          if (schema >= 3) 'affirmations': current['affirmations'],
          if (schema >= 4) 'routine': [],
        };
        await store.apply(await store.preview(learn(older)));
      }
      final data = await store.load();
      expect(data['records'], current['records']);
      expect(data['routine'], current['routine']);
      expect(() => learn({...current, 'schema': 4}), throwsFormatException);
    },
  );

  test(
    'two conflicting personal lines survive and favorites follow the new line',
    () async {
      final previous = library();
      final lines = (previous['affirmations'] as JsonObject)['custom'] as List;
      lines.single['text'] = 'Existing native line';
      await store.apply(await store.preview(learn(previous)));
      final incoming = learn(library());
      final plan = await store.preview(incoming);
      expect(plan.counts.conflicts, 1);
      (plan.backup.payload['affirmations'] as JsonObject)['custom'] = [];
      await store.apply(plan);
      final resume = await store.load();
      final merged = (resume['custom'] as List).cast<JsonObject>();
      expect(merged.map((row) => row['text']), [
        'Existing native line',
        'Café 漢字 🧠 é',
      ]);
      expect(merged.first['id'], custom);
      expect(merged.last['id'], isNot(custom));
      expect(resume['favorites'], [custom, merged.last['id']]);
      final again = await store.preview(incoming);
      expect(again.counts.added, 0);
      expect(again.counts.conflicts, 0);
      await store.apply(again);
      expect(await store.load(), resume);
    },
  );

  test(
    'stale confirmations and unapproved settings replacement never write',
    () async {
      final imported = WebBackup.parse(fixture('site-preferences-v1'));
      final oldPreview = await store.preview(imported);
      await store.apply(await store.preview(learn(library())));
      await expectLater(store.apply(oldPreview), throwsFormatException);
      await store.apply(await store.preview(imported));
      final light = learn({...imported.payload, 'theme': 'light'});
      final conflict = await store.preview(light);
      expect(conflict.counts.conflicts, 1);
      await store.apply(conflict);
      expect((await store.load())['site'], imported.payload);
      await store.apply(await store.preview(light), replace: true);
      expect((await store.load())['site'], light.payload);
    },
  );

  test(
    'fingerprints match site canonical JSON and invalid dates are rejected',
    () {
      final snapshot = {
        'schema': 1,
        'fields': {'description': 'A synthetic guide.'},
      };
      const fingerprint =
          'f9285ff41e78d544c37ec3f8aca0c885f1fcc08740dfc3d031546dae145a9b2c';
      expect(backupDigest(snapshot), fingerprint);
      final row = {
        'id': '00000000-0000-4000-8000-000000000123',
        'subject': 'OCF-FND-002',
        'markedAt': '2026-01-01T00:00:00.000Z',
        'guide': {
          'commit': 'a' * 40,
          'locale': 'en-US',
          'fingerprint': fingerprint,
          'snapshot': snapshot,
        },
        'recording': null,
        'external': null,
      };
      expect(
        learn({
          'schema': 1,
          'records': [row],
        }).scope,
        WebBackupScope.privateLibrary,
      );
      expect(
        () => learn({
          'schema': 1,
          'records': [
            {...row, 'markedAt': '2026-02-31T00:00:00.000Z'},
          ],
        }),
        throwsFormatException,
      );
      (snapshot['fields'] as Map)['description'] =
          'Not the fingerprinted guide.';
      expect(
        () => learn({
          'schema': 1,
          'records': [row],
        }),
        throwsFormatException,
      );
    },
  );

  test('duplicate identities across UUID and mark date are rejected', () {
    final value = library();
    final records = value['records'] as List;
    records.add({
      ...records.first as JsonObject,
      'markedAt': '2026-01-02T00:00:00.000Z',
      'id': '00000000-0000-4000-8000-000000000100',
    });
    expect(() => learn(value), throwsFormatException);
  });

  test('abandoned stage, malformed files and oversized input leave previous state intact', () async {
    await store.apply(await store.preview(learn(library())));
    final file = File('${sandbox.path}/website-library.json');
    final before = await file.readAsBytes();
    final stage = await Directory('${sandbox.path}/.website-import-stopped')
        .create();
    await File('${stage.path}/library.json').writeAsString('truncated');
    final tooLarge = File('${sandbox.path}/oversize.json');
    await tooLarge.writeAsString('x' * (WebBackup.maxBytes + 1));
    await expectLater(WebBackup.read(tooLarge), throwsFormatException);
    expect(
      () => WebBackup.parse('{"schema":1,"records":["bad"]}'),
      throwsFormatException,
    );
    expect((await store.load())['records'], library()['records']);
    expect(await file.readAsBytes(), before);
  });
  test(
    'personal affirmations create, edit, save as native backup, and delete',
    () async {
      final original = allSections();
      final private = original['library'] as JsonObject;
      final affirmations = private['affirmations'] as JsonObject;
      (affirmations['favorites'] as List).add('starter:letting-go:1');
      await store.apply(await store.preview(learn(unified(original))));
      final before = await store.load();
      final id = await store.saveCustomAffirmation(
        text: '  A line with café 🌱\nand two paragraphs.  ',
        category: ' calm ',
      );
      expect(
        id,
        matches(
          RegExp(
            r'^custom:[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          ),
        ),
      );
      final reopened = WebBackupStore(sandbox);
      final stored = await reopened.load();
      expect(stored['custom'], [
        ...(before['custom'] as List),
        {
          'id': id,
          'text': 'A line with café 🌱\nand two paragraphs.',
          'category': 'calm',
        },
      ]);
      final edited = await reopened.saveCustomAffirmation(
        id: custom,
        text: 'Revised imported line.',
        category: 'focus',
      );
      expect(edited, custom);
      final afterEdit = await reopened.load();
      expect((afterEdit['custom'] as List).first, {
        'id': custom,
        'text': 'Revised imported line.',
        'category': 'focus',
      });
      expect(afterEdit['favorites'], before['favorites']);

      final target = await sandbox.createTemp('restore-');
      final relocated = WebBackupStore(target);
      await relocated.applyNativeRestore(
        await relocated.reviewNativeRestore(afterEdit),
      );
      expect(await relocated.load(), afterEdit);

      await reopened.removeCustomAffirmation(custom);
      final result = await reopened.load();
      expect((result['custom'] as List).single['id'], id);
      expect(result['favorites'], ['starter:letting-go:1']);
      for (final key in ['records', 'flags', 'routine', 'site', 'smart']) {
        expect(result[key], before[key], reason: key);
      }
    },
  );

  test(
    'malformed or unknown affirmation mutations leave bytes unchanged',
    () async {
      await store.apply(await store.preview(learn(library())));
      final path = File('${sandbox.path}/website-library.json');
      final before = await path.readAsBytes();
      const absent = 'custom:00000000-0000-4000-8000-000000000999';
      for (final (id, text, category) in [
        (null, '   ', 'calm'),
        (null, 'too\tmuch', 'calm'),
        (null, 'a' * 501, 'calm'),
        (null, 'valid', 'Not a valid slug'),
        (null, 'valid', ''),
        ('starter:letting-go:1', 'not a personal ID', 'calm'),
        (absent, 'unknown edit', 'calm'),
        (custom, 'not\u0000a line', 'calm'),
      ]) {
        await expectLater(
          store.saveCustomAffirmation(id: id, text: text, category: category),
          throwsFormatException,
        );
      }
      await expectLater(
        store.removeCustomAffirmation(absent),
        throwsFormatException,
      );
      await expectLater(
        store.removeCustomAffirmation('starter:letting-go:1'),
        throwsFormatException,
      );
      expect(await path.readAsBytes(), before);
    },
  );

  test(
    'serialized concurrent creates and no-op edits keep both identities',
    () async {
      final ids = await Future.wait([
        store.saveCustomAffirmation(text: 'First', category: 'calm'),
        store.saveCustomAffirmation(text: 'Second', category: 'calm'),
      ]);
      expect(ids.toSet(), hasLength(2));
      final previous = await store.load();
      final path = File('${sandbox.path}/website-library.json');
      final old = DateTime.utc(2020);
      await path.setLastModified(old);
      expect(
        await store.saveCustomAffirmation(
          id: ids.first,
          text: '  First  ',
          category: 'calm',
        ),
        ids.first,
      );
      expect(await store.load(), previous);
      expect((await path.lastModified()).toUtc(), old);
    },
  );

  test(
    'browse flags save locally and merge concurrent changes without duplicates',
    () async {
      final local = await Directory.systemTemp.createTemp('ocf-browse-flags-');
      addTearDown(() => local.delete(recursive: true));
      final store = WebBackupStore(local);
      await Future.wait([
        store.setBrowseFlag('OCF-BOD-003', 'todo', true),
        store.setBrowseFlag('OCF-BOD-003', 'favorite', true),
        store.setBrowseFlag('OCF-BOD-003', 'todo', true),
      ]);
      expect(
        (await store.load())['flags'],
        unorderedEquals([
          {'subject': 'OCF-BOD-003', 'kind': 'todo'},
          {'subject': 'OCF-BOD-003', 'kind': 'favorite'},
        ]),
      );
      await expectLater(
        store.setBrowseFlag('unknown', 'todo', true),
        throwsFormatException,
      );
      await store.setBrowseFlag('OCF-BOD-003', 'todo', false);
      expect((await WebBackupStore(local).load())['flags'], [
        {'subject': 'OCF-BOD-003', 'kind': 'favorite'},
      ]);
    },
  );
}
