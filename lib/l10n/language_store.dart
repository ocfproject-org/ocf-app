// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../media.dart';
import '../portable_store_access.dart';

enum OcfLanguage {
  device(null),
  english(Locale('en')),
  spanish(Locale('es')),
  brazilianPortuguese(Locale('pt', 'BR')),
  french(Locale('fr')),
  simplifiedChinese(Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans'));

  const OcfLanguage(this.locale);
  final Locale? locale;

  // Keep unreviewed drafts out of the production selector and resolution.
  // Promote only after verifying coverage and behavior of shipped screens.
  static const approvedChoices = [device, english];

  OcfLanguage get approvedOrDevice =>
      approvedChoices.contains(this) ? this : device;

  // Explicit order: an unsupported device language falls back to English.
  static final supportedLocales = List<Locale>.unmodifiable(
    approvedChoices.map((choice) => choice.locale).whereType<Locale>(),
  );

  /// Regional and script-specific translations must not act as a generic
  /// language fallback (for example, pt-PT must not silently become pt-BR).
  /// A deliberately approved generic locale, such as es, can still match
  /// regional preferences. Chinese is an explicit exception only for
  /// script-qualified Hans or scriptless CN/SG (safe Simplified inference).
  /// Never infer from bare zh, Traditional regions, or an explicit Hant
  /// script. Preserve the OS preference order and exact admitted choices.
  static Locale resolveLocale(
    List<Locale>? preferred,
    Iterable<Locale> supported,
  ) {
    for (final request in preferred ?? const <Locale>[]) {
      if (request.languageCode == 'zh') {
        final simplified = request.scriptCode == 'Hans' ||
            (request.scriptCode == null &&
                (request.countryCode == 'CN' || request.countryCode == 'SG'));
        final admitted = simplifiedChinese.locale!;
        if (simplified && supported.contains(admitted)) return admitted;
        continue;
      }
      if (supported.contains(request)) return request;
      for (final candidate in supported) {
        if (candidate.languageCode == request.languageCode &&
            (candidate.scriptCode == null ||
                candidate.scriptCode == request.scriptCode) &&
            (candidate.countryCode == null ||
                candidate.countryCode == request.countryCode)) {
          return candidate;
        }
      }
    }
    return supported.firstWhere(
      (locale) => locale == english.locale,
      orElse: () => supported.first,
    );
  }
}

abstract interface class LanguageStore {
  Future<OcfLanguage> load();
  Future<void> save(OcfLanguage choice);
}

final class LocalLanguageStore implements LanguageStore {
  const LocalLanguageStore({this.root});
  final Directory? root;

  Future<Directory> _root() async => root ?? (await ManagedLibrary.open()).root;

  File _file(Directory root) => File('${root.path}/app-language-v1.txt');

  @override
  Future<OcfLanguage> load() async {
    final root = await _root();
    return PortableStoreAccess.read(root, () async {
      final file = _file(root);
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
              FileSystemEntityType.file ||
          await file.length() > 40)
        return OcfLanguage.device;
      final code = (await file.readAsString()).trim();
      return OcfLanguage.values.firstWhere(
        (choice) => choice.name == code,
        orElse: () => OcfLanguage.device,
      );
    });
  }

  @override
  Future<void> save(OcfLanguage choice) async {
    final root = await _root();
    await PortableStoreAccess.write(root, () async {
      await root.create(recursive: true);
      final staging = await root.createTemp('.app-language-');
      try {
        final file = await File('${staging.path}/choice')
            .writeAsString('${choice.name}\n', flush: true);
        await file.rename(_file(root).path);
      } finally {
        await staging.delete(recursive: true);
      }
    });
  }
}
