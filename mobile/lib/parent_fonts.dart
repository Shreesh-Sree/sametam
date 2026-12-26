import 'package:flutter/services.dart';

import 'api.dart';

const parentFontDeadline = Duration(seconds: 10);

typedef ParentFontLoader = Future<void> Function(ParentLanguage language);

/// FontManifest includes only the core UI fonts and the seven
/// letters-only files that draw language names. Other scripts are
/// ordinary local asset bytes; only a chosen language requests its font.
/// Successful registrations are retained for this app process, and an error
/// removes the cached Future so a user can retry without starting a session.
final _loading = <String, Future<void>>{};
final _registered = <String>{};

const _assets = {
  'AnekTelugu': 'fonts/anek_telugu/AnekTelugu.ttf',
  'AnekMalayalam': 'fonts/anek_malayalam/AnekMalayalam.ttf',
  'AnekKannada': 'fonts/anek_kannada/AnekKannada.ttf',
  'AnekBangla': 'fonts/anek_bangla/AnekBangla.ttf',
  'AnekGujarati': 'fonts/anek_gujarati/AnekGujarati.ttf',
  'AnekGurmukhi': 'fonts/anek_gurmukhi/AnekGurmukhi.ttf',
  'AnekOdia': 'fonts/anek_odia/AnekOdia.ttf',
};

Future<void> loadParentFont(ParentLanguage language) {
  if (language.coreFont || _registered.contains(language.font))
    return Future.value();
  return _loading.putIfAbsent(language.font, () async {
    try {
      final asset = _assets[language.font];
      if (asset == null) throw StateError('Unsupported parent script');
      // Bound both asset retrieval and registration to one deadline. A late
      // byte response is never registered by the expired attempt.
      final clock = Stopwatch()..start();
      final bytes = await rootBundle.load(asset).timeout(parentFontDeadline);
      final remaining = parentFontDeadline - clock.elapsed;
      if (remaining <= Duration.zero) throw StateError('Font deadline elapsed');
      final loader = FontLoader(language.font)..addFont(Future.value(bytes));
      await loader.load().timeout(remaining);
      _registered.add(language.font);
    } finally {
      _loading.remove(language.font);
    }
  });
}
