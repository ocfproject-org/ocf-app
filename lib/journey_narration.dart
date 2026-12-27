// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/strings.dart';
import 'template_preparation.dart';

String? _scriptLocale(String tag) =>
    switch (tag.replaceAll('_', '-').split('-').first) {
      'en' => 'en-US',
      'es' => 'es',
      'pt' => 'pt-BR',
      'fr' => 'fr',
      'zh' => 'zh-Hans',
      _ => null,
    };

/// Original OCF text for personal local narration, separate from the admitted
/// shared-take catalogue. This never assigns an audio identity.
String? preparationReading(
  String raw,
  String locale,
  PreparationSelection selection,
) {
  final lang = _scriptLocale(locale);
  if (lang == null || selection.option == PreparationOption.off) return null;
  final data = jsonDecode(raw);
  if (data is! Map || data['schema'] != 1)
    throw const FormatException('Invalid preparation readings.');
  final keys =
      data['sections']['${selection.part.id}.${selection.option.name}'];
  final entries = data['locales'][lang];
  if (keys is! List || entries is! Map || keys.isEmpty) return null;
  final words = <String>[];
  for (final key in keys) {
    final row = entries[key];
    if (row is! Map ||
        row['text'] is! String ||
        (row['text'] as String).trim().isEmpty ||
        (row['text'] as String).contains('{{'))
      return null;
    words.add(row['text'] as String);
  }
  return words.join('\n\n');
}

typedef LocalPreparationReading = ({
  String name,
  String? wording,
  String notes,
  Locale? locale,
});

Future<LocalPreparationReading> localPreparationReading(
  BuildContext context,
  PreparationStep wanted,
) async {
  final copy = ocfStrings(context);
  final locale = Localizations.localeOf(context);
  final part = switch (wanted.part) {
    PreparationPart.comfort => copy.fjPartBodyComfort,
    PreparationPart.box => copy.fjPartPreparation,
    PreparationPart.relaxation => copy.fjPartRelaxation,
    PreparationPart.tuning => copy.fjPartResonantTuning,
    PreparationPart.energyBall => copy.fjPartEnergyBall,
    PreparationPart.focusTen => copy.fjPartFocusTen,
  };
  final option = switch (wanted.option) {
    PreparationOption.full => copy.fjOptionFull,
    PreparationOption.short => copy.fjOptionShort,
    PreparationOption.reminder => copy.fjOptionReminder,
    PreparationOption.off => copy.fjOptionOff,
  };
  String? wording;
  try {
    wording = preparationReading(
      await rootBundle.loadString('assets/help/journey-narration.json'),
      locale.toLanguageTag(),
      wanted.selection,
    );
  } on Exception {
    // Never mark missing words as an admitted source or substitute English.
  }
  final notes = wording == null
      ? copy.fjRecordNoSource
      : wanted.part == PreparationPart.tuning
      ? '${copy.fjRecordPreparationPacing}\n\n${copy.fjRecordTuningPacing}'
      : wanted.part == PreparationPart.focusTen
      ? '${copy.fjRecordPreparationPacing}\n\n${copy.fjRecordCountPacing}'
      : copy.fjRecordPreparationPacing;
  return (
    name: '$part · $option',
    wording: wording,
    notes: notes,
    locale: wording == null ? null : locale,
  );
}

const _en = [
  'zero',
  'one',
  'two',
  'three',
  'four',
  'five',
  'six',
  'seven',
  'eight',
  'nine',
  'ten',
  'eleven',
  'twelve',
  'thirteen',
  'fourteen',
  'fifteen',
  'sixteen',
  'seventeen',
  'eighteen',
  'nineteen',
];
const _es = [
  'cero',
  'uno',
  'dos',
  'tres',
  'cuatro',
  'cinco',
  'seis',
  'siete',
  'ocho',
  'nueve',
  'diez',
  'once',
  'doce',
  'trece',
  'catorce',
  'quince',
  'dieciséis',
  'diecisiete',
  'dieciocho',
  'diecinueve',
  'veinte',
  'veintiuno',
  'veintidós',
  'veintitrés',
  'veinticuatro',
  'veinticinco',
  'veintiséis',
  'veintisiete',
  'veintiocho',
  'veintinueve',
];
const _pt = [
  'zero',
  'um',
  'dois',
  'três',
  'quatro',
  'cinco',
  'seis',
  'sete',
  'oito',
  'nove',
  'dez',
  'onze',
  'doze',
  'treze',
  'quatorze',
  'quinze',
  'dezesseis',
  'dezessete',
  'dezoito',
  'dezenove',
];
const _fr = [
  'zéro',
  'un',
  'deux',
  'trois',
  'quatre',
  'cinq',
  'six',
  'sept',
  'huit',
  'neuf',
  'dix',
  'onze',
  'douze',
  'treize',
  'quatorze',
  'quinze',
  'seize',
  'dix-sept',
  'dix-huit',
  'dix-neuf',
];
const _zh = ['零', '一', '二', '三', '四', '五', '六', '七', '八', '九'];

String _number(String locale, int n) {
  assert(n >= 1 && n <= 99);
  final t = n ~/ 10, u = n % 10;
  switch (locale) {
    case 'es':
      if (n < _es.length) return _es[n];
      final ten = [
        '',
        '',
        '',
        'treinta',
        'cuarenta',
        'cincuenta',
        'sesenta',
        'setenta',
        'ochenta',
        'noventa',
      ][t];
      return u == 0 ? ten : '$ten y ${_es[u]}';
    case 'pt-BR':
      if (n < _pt.length) return _pt[n];
      final ten = [
        '',
        '',
        'vinte',
        'trinta',
        'quarenta',
        'cinquenta',
        'sessenta',
        'setenta',
        'oitenta',
        'noventa',
      ][t];
      return u == 0 ? ten : '$ten e ${_pt[u]}';
    case 'fr':
      if (n < _fr.length) return _fr[n];
      if (n == 80) return 'quatre-vingts';
      if (n > 80) return 'quatre-vingt-${_fr[n - 80]}';
      if (n == 71) return 'soixante et onze';
      if (n >= 70) return 'soixante-${_fr[n - 60]}';
      final ten = [
        '',
        '',
        'vingt',
        'trente',
        'quarante',
        'cinquante',
        'soixante',
      ][t];
      return u == 0
          ? ten
          : u == 1
          ? '$ten et un'
          : '$ten-${_fr[u]}';
    case 'zh-Hans':
      return n < 10
          ? _zh[n]
          : '${t == 1 ? '' : _zh[t]}十${u == 0 ? '' : _zh[u]}';
    case 'en-US':
      if (n < _en.length) return _en[n];
      final ten = [
        '',
        '',
        'twenty',
        'thirty',
        'forty',
        'fifty',
        'sixty',
        'seventy',
        'eighty',
        'ninety',
      ][t];
      return u == 0 ? ten : '$ten-${_en[u]}';
    default:
      return '$n'; // Spoken number, without an unrelated English fallback.
  }
}

/// One actual speakable sequence for the selected inclusive range. The editor
/// stores a single line so existing JSON recipes remain easy to share.
String journeyCountWords(String tag, int from, int to) {
  if (from < 1 || from > 99 || to < 1 || to > 99)
    throw const FormatException('Invalid count range.');
  final locale = _scriptLocale(tag) ?? '';
  final numbers = List.generate(
    (to - from).abs() + 1,
    (i) => from + i * (from <= to ? 1 : -1),
  );
  return numbers
      .map((n) {
        final word = _number(locale, n);
        return locale == 'zh-Hans'
            ? '$word。'
            : '${word[0].toUpperCase()}${word.substring(1)}.';
      })
      .join(' ');
}

/// Historical default instruction, precisely matched across previously
/// shipped languages. A custom script or previously accepted audio is never
/// silently touched. The explicit record action can replace this default.
bool isLegacyCountInstruction(String words, int from, int to) => <String>{
  'Please count slowly from $from to $to.',
  'Por favor, cuenta lentamente del $from al $to.',
  'Por favor, conte lentamente de $from a $to.',
  'Veuillez compter lentement de $from à $to.',
  '请从 $from 慢慢数到 $to。',
}.contains(words);
