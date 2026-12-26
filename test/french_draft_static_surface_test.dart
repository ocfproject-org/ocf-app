// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/official_guide_search.dart';
import 'package:ocf_preview/l10n/language_store.dart';
import 'package:ocf_preview/l10n/mix_website_backup_copy.dart';
import 'package:ocf_preview/l10n/playback_copy.dart';
import 'package:ocf_preview/listening_help.dart';
import 'package:ocf_preview/reality_practice.dart';

void main() {
  final fr = lookupAppLocalizations(const Locale('fr'));
  final en = lookupAppLocalizations(const Locale('en'));
  test(
    'draft French UI and native Help resolve without enabling admission',
    () {
      expect(OcfLanguage.approvedChoices, [
        OcfLanguage.device,
        OcfLanguage.english,
      ]);
      expect(OcfLanguage.french.approvedOrDevice, OcfLanguage.device);
      final french = appHelpGuides(fr);
      final english = appHelpGuides(en);
      expect(french.map((a) => a.id), english.map((a) => a.id));
      for (var i = 0; i < english.length; i++) {
        expect(
          french[i].sections.map((s) => s.id),
          english[i].sections.map((s) => s.id),
        );
        for (var j = 0; j < english[i].sections.length; j++) {
          final l = french[i].sections[j], r = english[i].sections[j];
          expect(l.blocks.length, r.blocks.length);
          for (var k = 0; k < l.blocks.length; k++) {
            expect(l.blocks[k].text, isNot(contains('{{')));
            expect(l.blocks[k].text, isNot(r.blocks[k].text));
          }
        }
      }
      expect(
        french.singleWhere((a) => a.id == 'app-player').title,
        'Lecture et minuteries',
      );
    },
  );
  test('French listening overlay retains every English reference identity', () {
    final base = ListeningHelp.parse(
      File('assets/help/listening-help.json').readAsStringSync(),
    );
    final localized = base.localized(
      File('assets/help/listening-help-fr.json').readAsStringSync(),
      tag: 'fr',
      preparationTitle: fr.guidePreparationTitle,
    );
    expect(localized.articles.length, 4);
    for (var i = 0; i < base.articles.length; i++) {
      final a = base.articles[i], b = localized.articles[i];
      expect(a.id, b.id);
      expect(a.uri, b.uri);
      expect(a.sections.length, b.sections.length);
      for (var j = 0; j < a.sections.length; j++) {
        final r = a.sections[j], l = b.sections[j];
        expect(r.id, l.id);
        expect(r.blocks.length, l.blocks.length);
        for (var k = 0; k < r.blocks.length; k++) {
          expect(
            r.blocks[k].links.map((v) => v.uri),
            l.blocks[k].links.map((v) => v.uri),
          );
          expect(l.blocks[k].text, isNot(contains('{{')));
        }
      }
    }
  });
  test('French search handles ligatures without changing earlier locales', () {
    expect(foldPriorityGuideSearch('Cœur et Énergie', french: true), 'coeur et energie');
    expect(foldPriorityGuideSearch('Cœur et Énergie'), 'cœur et energie');
    expect(fr.regularLanguageHelp, contains('le français'));
    expect(en.regularLanguageHelp, contains('French'));
  });
  test('French helper strings retain local data and playback semantics', () {
    final play = PlaybackCopy(fr);
    expect(play.localOff, 'Désactivé');
    expect(
      play.focusPreset('focus-11-older-flac', 'original'),
      'Focus 11 · Anciens profils expérimentaux',
    );
    expect(
      play.smartControl('energy-ball', english: 'Energy Ball'),
      'Boule d’énergie',
    );
    expect(play.coverCount(true, 2), '2 blocs');
    expect(
      const MixWebsiteBackupCopy('fr').pickerFailure('English platform detail'),
      'Le sélecteur de documents n’a pas pu lire la sauvegarde.',
    );
    expect(realityGuideCopy('fr').tips[1].$2, contains('ne sautez pas'));
  });
}
