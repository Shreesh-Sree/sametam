// Pictures of the running widgets with the bundled fonts, at three phone
// widths and on a tablet.
//
//   flutter test test/look_test.dart                    compare
//   flutter test test/look_test.dart --update-goldens   accept a new look
//
// The pictures were made on Linux. Other systems smooth text differently, so
// a mismatch there is not by itself a fault.
@Tags(['look'])
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_reading/api.dart';
import 'package:shared_reading/main.dart';
import 'package:shared_reading/parent_fonts.dart';

import 'shell_test.dart' show ShellHarness, demoWording, tapId, viewport;

const sizes = {
  'phone360': Size(360, 800),
  'phone390': Size(390, 844),
  'phone430': Size(430, 932),
  'tablet': Size(820, 1180),
};

Future<void> loadAppFonts() async {
  final manifest = {
    'AnekLatin': 'anek_latin/AnekLatin',
    'AnekDevanagari': 'anek_devanagari/AnekDevanagari',
    'AnekTamil': 'anek_tamil/AnekTamil',
    'TiroDevanagariHindi': 'tiro_devanagarihindi/TiroDevanagariHindi',
    'TiroTamil': 'tiro_tamil/TiroTamil',
    for (final n in [
      'Telugu',
      'Malayalam',
      'Kannada',
      'Bangla',
      'Gujarati',
      'Gurmukhi',
      'Odia',
    ])
      'Name$n': 'names/Name$n',
  };
  for (final entry in manifest.entries) {
    await (FontLoader(
      entry.key,
    )..addFont(rootBundle.load('fonts/${entry.value}.ttf'))).load();
  }
  await (FontLoader(
    'MaterialIcons',
  )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  for (final parent in ParentLanguage.values) {
    await loadParentFont(parent);
  }
}

void main() {
  setUpAll(loadAppFonts);

  Future<void> look(String name) => expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('looks/$name.png'),
  );

  for (final MapEntry(key: device, value: size) in sizes.entries) {
    testWidgets('app looks right on $device', (t) async {
      viewport(t, size: size);
      final h = ShellHarness(multilingual: true);
      await t.pumpWidget(SametamShell(previewApi: h.api));
      await t.pumpAndSettle();
      await look('$device-1-welcome');
      await tapId(t, 'guest-preview');
      await look('$device-2-home');
      await tapId(t, 'nav-settings');
      await look('$device-3-settings');
      await tapId(t, 'nav-library');
      await look('$device-4-languages');
      await tapId(t, 'start-story');
      await look('$device-5-ask');
      await tapId(t, 'text-fallback');
      await look('$device-6-lift');
      await tapId(t, 'answer-heard');
      await look('$device-7-reveal');
      expect(t.takeException(), isNull);
      h.api.dispose();
    });
  }

  // The longest questions are the ones that split before. The buttons are in
  // each parent's language too, so every reading screen is pictured.
  for (final parent in ParentLanguage.values) {
    testWidgets('${parent.englishName} longest question at 360', (t) async {
      viewport(t, size: const Size(360, 800));
      final h = ShellHarness(multilingual: true);
      await t.pumpWidget(SametamShell(previewApi: h.api));
      await t.pumpAndSettle();
      await tapId(t, 'guest-preview');
      await tapId(t, 'nav-library');
      await tapId(t, 'parent-${parent.code}');
      await tapId(t, 'start-story');
      await tapId(t, 'text-fallback');
      await tapId(t, 'answer-heard');
      await tapId(t, 'next');
      expect(find.text(demoWording[parent.code]![1][0]), findsOneWidget);
      await look('question2-${parent.code}');
      await tapId(t, 'text-fallback');
      await look('lift2-${parent.code}');
      await tapId(t, 'answer-heard');
      await look('meaning2-${parent.code}');
      for (final id in ['next', 'text-fallback', 'answer-heard', 'next']) {
        await tapId(t, id);
      }
      await look('ending-${parent.code}');
      h.api.dispose();
    });
  }
}
