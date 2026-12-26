// SPDX-License-Identifier: Apache-2.0
// Exact draft guide projection reused by the admitted ordinary locale adapter.
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import 'cue_prose_locales.dart';
import 'official_guides.dart';
import 'regular_locale_pins.dart';

final regularGuideIndexSha = regularEnglishAssets['assets/catalog/documentation-index.json']!;
final _detailSha = regularEnglishAssets['assets/catalog/function-guides.json']!;
const _source = '22e65458a575e0a876a46f5d76b779521f758dc4';
const _index = 'assets/catalog/documentation-index.json';
const _prefix = 'assets/catalog/function-locales-draft/';
final _pins = {
  for (final locale in regularLocaleTags)
    locale: (
      browse: regularLocalizedAssets['${_prefix}browse-cues-$locale.json']!,
      index: regularLocalizedAssets['$_prefix$locale.json']!,
      prose: regularLocalizedAssets['${_prefix}cue-prose-$locale.json']!,
      extra: regularLocalizedAssets['${_prefix}guide-supplement-$locale.json']!,
    ),
};
final _unsafe = RegExp(r'[\u0000-\u0008\u000B-\u001F\u007F\u202A-\u202E\u2066-\u2069]');
const _category = {
  'es': {
    'automation': 'Automatización', 'body': 'Cuerpo', 'cognition': 'Cognición',
    'communication': 'Comunicación', 'emergency': 'Emergencia', 'emotion': 'Emoción',
    'experimental': 'Experimental', 'foundation': 'Fundamentos', 'lifestyle': 'Estilo de vida',
    'performance': 'Rendimiento', 'sensory': 'Sensorial', 'sleep': 'Sueño',
  },
  'pt-BR': {
    'automation': 'Automação', 'body': 'Corpo', 'cognition': 'Cognição',
    'communication': 'Comunicação', 'emergency': 'Emergência', 'emotion': 'Emoção',
    'experimental': 'Experimental', 'foundation': 'Fundamentos', 'lifestyle': 'Estilo de vida',
    'performance': 'Desempenho', 'sensory': 'Sensorial', 'sleep': 'Sono',
  },
  'fr': {
    'automation': 'Automatisation', 'body': 'Corps', 'cognition': 'Cognition',
    'communication': 'Communication', 'emergency': 'Urgence', 'emotion': 'Émotion',
    'experimental': 'Expérimental', 'foundation': 'Fondations', 'lifestyle': 'Mode de vie',
    'performance': 'Performance', 'sensory': 'Sensoriel', 'sleep': 'Sommeil',
  },
  'zh-Hans': {
    'automation': '自动化', 'body': '身体', 'cognition': '认知',
    'communication': '沟通', 'emergency': '应急', 'emotion': '情绪',
    'experimental': '实验', 'foundation': '基础', 'lifestyle': '生活方式',
    'performance': '表现', 'sensory': '感官', 'sleep': '睡眠',
  },
};
typedef _Preparation = ({String title, String category, String transcript});
final _prepPins = {
  for (final locale in regularLocaleTags)
    locale: regularLocalizedAssets['assets/catalog/preparation-locales-draft/$locale.json']!,
};
typedef _Pack = ({
  Map<String, OfficialGuide> guides,
  _Preparation preparation,
  Map<String, LocalizedCueProse> commands,
  Map<String, String> displayCues,
  Map<String, String> supplemental,
});

Never _reject() => throw const FormatException('Invalid pinned regular guide draft.');
String _sha(String s) => sha256.convert(utf8.encode(s)).toString();
String _text(Object? text, int max) {
  if (text is! String || text.trim().isEmpty || text.length > max || _unsafe.hasMatch(text)) _reject();
  return text;
}
Map<String, dynamic> _map(Object? x) => x is Map<String, dynamic> ? x : _reject();
List<dynamic> _rows(Object? x, int n) => x is List && x.length == n ? x : _reject();
bool _keys(Map<String,dynamic> x, Set<String> keys) => x.length==keys.length && x.keys.toSet().containsAll(keys);
Map<String, dynamic> _get(String raw) => _map(jsonDecode(raw));

/// Draft-only overlay; reviewed production resolvers are not called or modified.
/// No official cue, guide link target, recording identity, or status originates here.
class RegularGuidePreview {
  RegularGuidePreview._(this._packs);
  final Map<String, _Pack> _packs;
  _Preparation? preparation(String locale) => _packs[locale]?.preparation;
  String? displayCue(String? id, String locale) =>
      id == null ? null : _packs[locale]?.displayCues[id];
  String? preparationInstructions(String locale) {
    if (!_packs.containsKey(locale)) return null;
    // These are the localized versions of the canonical, hash-bound preparation
    // instructions, not an excerpt of the recording or localized transcript.
    return switch (locale) {
      'es' => 'Completa el Aprendizaje de preparación antes de usar cualquier función de OCF. Solo quienes ya hayan aprendido con la pista oficial de preparación de Human Plus pueden omitirlo.',
      'pt-BR' => 'Conclua o Aprendizado de preparação antes de usar qualquer função do OCF. Apenas quem já aprendeu com a faixa oficial de preparação do Human Plus pode pular essa etapa.',
      'fr' => 'Terminez l’apprentissage de la préparation avant d’utiliser une fonction OCF. Seules les personnes ayant déjà appris l’exercice de préparation officiel Human Plus peuvent passer cette étape.',
      'zh-Hans' => "使用任何 OCF 功能前，请完成准备学习。只有已经掌握官方 Human Plus 准备录音的人才可以跳过此步骤。",
      _ => null,
    };
  }
  OfficialGuide? guide(String id,String locale) => _packs[locale]?.guides[id];
  LocalizedCueProse? prose(String? id,String locale) => id == null ? null : _packs[locale]?.commands[id];
  Map<String,String>? supplemental(String locale) => _packs[locale]?.supplemental;
  String? badge(String locale) => !_packs.containsKey(locale) ? null : switch(locale) {
    'es' => 'Traducción provisional',
    'pt-BR' => 'Tradução provisória',
    'fr' => 'Traduction provisoire',
    'zh-Hans' => "暂定翻译",
    _ => null,
  };

  static Future<RegularGuidePreview> load(AssetBundle assets, String canonicalDetail) async {
    final indexText = await assets.loadString(_index);
    if (_sha(indexText) != regularGuideIndexSha || _sha(canonicalDetail) != _detailSha) _reject();
    final metadata = _get(indexText);
    final detail = _get(canonicalDetail);
    if (metadata['source_commit'] != _source || detail['source'] != _source) _reject();
    final canonical = OfficialGuide.read(utf8.encode(indexText));
    final categories = {
      for (final row in _rows(metadata['functions'], 59))
        _map(row)['function_id']: _map(row)['primary_category'],
    };
    final guidesRaw = _map(detail['guides']);
    if (canonical.length != 59 || !_keys(guidesRaw,canonical.keys.toSet())) _reject();
    final commands = <String, ({String function, Map<String,dynamic> cmd})>{};
    final supplements = <String, ({String source,String? function})>{};
    void reasons(String prefix, Object? input) {
      if (input is! List) _reject();
      for (final (i, item) in input.indexed) {
        final row = _map(item);
        supplements['$prefix/$i/reason'] = (source:row['reason'] as String,function:row['id'] as String);
      }
    }
    for (final item in guidesRaw.entries) {
      final g = _map(item.value);
      final path = '/guides/${item.key}';
      if (g['tip'] case final String tip when tip.isNotEmpty) {
        supplements['$path/tip']=(source:tip,function:null);
      }
      for (final (i, text) in (g['duration'] as List).indexed) {
        supplements['$path/duration/$i']=(source:text as String,function:null);
      }
      reasons('$path/related',g['related']);
      for (final r in g['commands'] as List) {
        final cmd = _map(r);
        final id = cmd['command_id'] as String;
        if (commands.containsKey(id)) _reject();
        commands[id]=(function:item.key,cmd:cmd);
      }
    }
    for(final (i,item) in (detail['chains'] as List).indexed) {
      final row=_map(item);
      final path='/chains/$i';
      supplements['$path/title']=(source:row['title'] as String,function:null);
      reasons('$path/steps',row['steps']);
      reasons('$path/variations',row['variations']);
    }
    if(commands.length!=73||supplements.length!=264) _reject();
    final packs=<String,_Pack>{};
    for(final entry in _pins.entries) {
      if (!regularLocaleTags.contains(entry.key)) continue;
      final locale=entry.key;
      final pin=entry.value;
      Future<Map<String,dynamic>> exact(String file,String digest) async {
        final text=await assets.loadString('$_prefix$file.json');
        if (_sha(text)!=digest) _reject();
        final data=_get(text);
        if(data['schema_version']!=1||data['status']!='translation-draft'||data['locale']!=locale) _reject();
        return data;
      }
      final prepRaw = await assets.loadString('assets/catalog/preparation-locales-draft/$locale.json');
      if (_sha(prepRaw) != _prepPins[locale]) _reject();
      final prep = _get(prepRaw);
      if (!_keys(prep, {'schema_version', 'locale', 'status', 'source_commit', 'recording_id',
                       'title', 'category', 'transcript'}) ||
          prep['schema_version'] != 1 || prep['locale'] != locale ||
          prep['status'] != 'provisional' || prep['recording_id'] != 'preparation-learning' ||
          prep['source_commit'] != regularLocaleCoreRevision(locale)) _reject();
      final preparation = (
        title: _text(prep['title'], 256),
        category: _text(prep['category'], 256),
        transcript: _text(prep['transcript'], 64000),
      );
      final titles=await exact(locale,pin.index);
      final browse=await exact('browse-cues-$locale',pin.browse);
      if (browse['source_revision'] != regularLocaleCoreRevision(locale) ||
          browse['guide_sha256'] != _detailSha) _reject();
      final cueRows = _map(browse['functions']);
      if (!_keys(cueRows, canonical.keys.toSet())) _reject();
      final displayCues = <String, String>{};
      final prose=await exact('cue-prose-$locale',pin.prose);
      final extra=await exact('guide-supplement-$locale',pin.extra);
      final titleSource=_map(titles['source']);
      if(titleSource['path']!=_index||titleSource['sha256']!=regularGuideIndexSha||
         titleSource['catalog_source_commit']!=_source) _reject();
      for(final m in [prose,extra]) {
        if(m['source_locale']!='en-US'||m['source_commit']!=_source||m['guide_sha256']!=_detailSha) _reject();
      }
      final localized=<String,OfficialGuide>{};
      for(final item in _rows(titles['functions'],canonical.length)) {
        final row=_map(item);
        final id=row['function_id'];
        if(id is! String||localized.containsKey(id)||!_keys(row,{'function_id','title','description'})) _reject();
        final original=canonical[id]??_reject();
        final expectedCommands = _map(guidesRaw[id])['commands'] as List;
        final publishedOrder = [for (final cmd in expectedCommands) _map(cmd)['command_id']];
        final rows = _rows(cueRows[id], publishedOrder.length + (id == 'OCF-FND-001' ? 1 : 0));
        final cues = <String>[];
        for (final (ordinal, item) in rows.indexed) {
          final cueRow = _map(item);
          final command = cueRow['command_id'];
          if (command is! String || displayCues.containsKey(command) ||
              !_keys(cueRow, {'command_id', 'cue'}) ||
              (ordinal < publishedOrder.length && command != publishedOrder[ordinal]) ||
              (ordinal >= publishedOrder.length && command != 'OCF-CMD-FND-001-ACCESS-CLOSE')) _reject();
          final cue = _text(cueRow['cue'], 512);
          displayCues[command] = cue;
          cues.add(cue);
        }
        localized[id]=OfficialGuide(title:_text(row['title'],512),description:_text(row['description'],2000),
          category:_category[locale]?[categories[id]] ?? _reject(),cues:List.unmodifiable(cues),examples:original.examples);
      }
      // The older proof-bound prose retained these cue mentions verbatim.
      // Project only those reviewed mentions through the same canonical IDs
      // as the display; in particular Plus Release is Insulate's mode here.
      const mentions = {
        'Plus Food Less': 'OCF-CMD-BOD-010-FOOD-LESS',
        'Plus Empathize': 'OCF-CMD-EMO-003-PRIMARY',
        'Plus Manifest': 'OCF-CMD-EXP-001-PRIMARY',
        'Plus Cancel': 'OCF-CMD-EXP-002-CANCEL',
        'Plus Release': 'OCF-CMD-EXP-002-RELEASE',
        'Plus Intuition': 'OCF-CMD-EXP-006-PRIMARY',
        'Plus Inflate': 'OCF-CMD-EXP-007-PRIMARY',
        'Plus Deflate': 'OCF-CMD-EXP-007-DEFLATE',
      };
      final mentionPattern = RegExp(
        r'\b(?:' + mentions.keys.map(RegExp.escape).join('|') + r')\b',
      );
      String renderMentions(String text) => text.replaceAllMapped(
        mentionPattern, (match) => displayCues[mentions[match[0]]] ?? _reject(),
      );
      final translatedProse=<String,LocalizedCueProse>{};
      for(final item in _rows(prose['commands'],commands.length)) {
        final row=_map(item);
        final id=row['command_id'];
        if(id is! String||translatedProse.containsKey(id)) _reject();
        final base=commands[id]??_reject();
        final cmd=base.cmd;
        if(row['function_id']!=base.function||row['spoken_cue_do_not_translate']!=cmd['cue']||
          row['status_do_not_change']!=cmd['status']) _reject();
        final steps=cmd['steps'] as List;
        final expected={
          for(final k in ['usage','explanation'])
            if((cmd[k] as String).isNotEmpty) k:cmd[k] as String,
          for(final (i,s) in steps.indexed) 'step_${i+1}':s as String,
        };
        final data=_map(row['text']);
        if(!_keys(data,expected.keys.toSet())) _reject();
        final words=<String,String>{};
        for(final e in expected.entries) {
          final pair=_map(data[e.key]);
          if(!_keys(pair,{'source','translation'})||pair['source']!=e.value) _reject();
          words[e.key]=renderMentions(_text(pair['translation'],4000));
        }
        translatedProse[id]=(usage:words['usage']??'',explanation:words['explanation']??'',
          steps:List.unmodifiable([for(var i=1;i<=steps.length;i++) words['step_$i']!]));
      }
      final fields=<String,String>{};
      for(final item in _rows(extra['fields'],supplements.length)) {
        final row=_map(item);
        final path=row['address'];
        if(path is! String||fields.containsKey(path)) _reject();
        final expected=supplements[path]??_reject();
        if(row['source']!=expected.source||row['function_id_do_not_change']!=expected.function) _reject();
        fields[path]=renderMentions(_text(row['translation'],2000));
      }
      packs[locale]=(preparation:preparation,guides:Map.unmodifiable(localized),commands:Map.unmodifiable(translatedProse),displayCues:Map.unmodifiable(displayCues),supplemental:Map.unmodifiable(fields));
    }
    return RegularGuidePreview._(Map.unmodifiable(packs));
  }
}
