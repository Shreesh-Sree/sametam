import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_reading/main.dart';

import 'look_test.dart' show loadAppFonts;
import 'shell_test.dart' show ShellHarness, tapId, viewport;

void main() {
  setUpAll(loadAppFonts);
  for (final size in [
    const Size(320, 568),
    const Size(360, 640),
    const Size(360, 800),
    const Size(390, 844),
  ]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final ui in ['english', 'hindi', 'tamil']) {
        testWidgets('draft visible before Start: $size $scale $ui', (t) async {
          viewport(t, size: size);
          t.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          final semantics = t.ensureSemantics();
          final h = ShellHarness(multilingual: true);
          await t.pumpWidget(SametamShell(previewApi: h.api));
          await t.pumpAndSettle();
          if (ui != 'english') await tapId(t, 'interface-$ui');
          await tapId(t, 'guest-preview');
          await tapId(t, 'open-library');

          final note = find.byKey(const ValueKey('start-draft-disclosure'));
          final start = find.byKey(const ValueKey('start-story'));
          expect(note, findsOneWidget);
          expect(start, findsOneWidget);
          // Scroll the actual paired disclosure/action into view on reflow.
          await Scrollable.ensureVisible(t.element(start), alignment: .65);
          await t.pumpAndSettle();
          final nr = t.getRect(note);
          final sr = t.getRect(start);
          expect(nr.top, greaterThanOrEqualTo(0));
          expect(nr.bottom, lessThanOrEqualTo(sr.top));
          expect(sr.bottom, lessThanOrEqualTo(size.height));
          expect(note.hitTestable(), findsOneWidget);
          expect(start.hitTestable(), findsOneWidget);
          expect(t.takeException(), isNull);
          final noteText = t.widget<Text>(
            find.descendant(of: note, matching: find.byType(Text)),
          );
          expect(noteText.data, isNotEmpty);
          expect(find.bySemanticsLabel(noteText.data!), findsWidgets);
          await t.tap(start);
          await t.pumpAndSettle();
          expect(find.byKey(const ValueKey('active-reading')), findsOneWidget);
          expect(t.takeException(), isNull);
          semantics.dispose();
          h.api.dispose();
        });
      }
    }
  }
}
