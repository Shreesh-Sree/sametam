// No word may be covered, cut off or split in two, on short phones, on phones
// held sideways and at double text size.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_reading/main.dart';

import 'covered.dart';
import 'look_test.dart' show loadAppFonts;
import 'shell_test.dart' show ShellHarness, tapId;

void phone(WidgetTester t, Size size, double scale) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('the check itself finds covered, cut and split words', (t) async {
    phone(t, const Size(320, 568), 1);
    Future<Set<String>> faults(Widget child) async {
      await t.pumpWidget(MaterialApp(home: Scaffold(body: child)));
      return coveredWords(t);
    }

    const words = Text('Plain words', style: TextStyle(fontSize: 20));
    expect(await faults(const Center(child: words)), isEmpty);
    expect(
      await faults(
        Stack(
          children: [
            const Positioned(top: 100, left: 60, child: words),
            Positioned(
              top: 90,
              left: 60,
              child: SizedBox(
                width: 200,
                height: 60,
                child: FilledButton(onPressed: () {}, child: const Text('Go')),
              ),
            ),
          ],
        ),
      ),
      contains(contains('is covered')),
    );
    expect(
      await faults(
        const Center(
          child: SizedBox(
            width: 90,
            child: Text('Unbreakable', style: TextStyle(fontSize: 30)),
          ),
        ),
      ),
      contains(contains('breaks inside a word')),
    );
    expect(await faults(const SizedBox(height: 40, child: words)), isEmpty);
    expect(
      await faults(
        Transform.translate(offset: const Offset(-40, 100), child: words),
      ),
      contains(contains('runs off the side')),
    );
  });

  const sizes = [
    Size(320, 568),
    Size(360, 640),
    Size(568, 320),
    Size(844, 390),
  ];
  for (final size in sizes) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final (ui, parent) in [
        ('English', 'hi-IN'),
        ('हिन्दी', 'ml-IN'),
        ('தமிழ்', 'ta-IN'),
      ]) {
        testWidgets('$parent, $ui, $size at $scale', (t) async {
          phone(t, size, scale);
          final h = ShellHarness(multilingual: true);
          Future<void> check(String screen) async =>
              expect(await coveredWords(t), isEmpty, reason: screen);
          await t.pumpWidget(SametamShell(previewApi: h.api));
          await t.pumpAndSettle();
          await t.ensureVisible(find.text(ui).first);
          await t.tap(find.text(ui).first);
          await t.pumpAndSettle();
          await check('welcome');
          await tapId(t, 'guest-preview');
          await check('home');
          await tapId(t, 'nav-settings');
          await check('settings');
          await tapId(t, 'nav-library');
          await check('library');
          // Before any scrolling, Start never shows without a draft note.
          final start = visiblePart(
            t.renderObject(find.byKey(const ValueKey('start-story'))),
            size,
          );
          final notes = [
            for (final key in ['languages-draft', 'start-draft-disclosure'])
              t.renderObject<RenderBox>(find.byKey(ValueKey(key))),
          ];
          if (start.height > 0) {
            expect(
              notes.any((n) => visiblePart(n, size).height >= n.size.height),
              isTrue,
              reason: 'Start shows without a draft note',
            );
          }
          await tapId(t, 'parent-$parent');
          await tapId(t, 'start-story');
          for (int turn = 1; turn <= 3; turn++) {
            await check('question $turn');
            await tapId(t, 'text-fallback');
            await check('lift $turn');
            await tapId(t, 'answer-heard');
            await check('meaning $turn');
            await tapId(t, 'next');
          }
          await check('ending');
          h.api.dispose();
        });
      }
    }
  }
}
