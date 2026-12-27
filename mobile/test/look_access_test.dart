// Accessibility of the redesigned screens: contrast, target size, names for
// screen readers, very large text, keyboard use and reduced motion.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_reading/api.dart';
import 'package:shared_reading/design/tokens.dart';
import 'package:shared_reading/main.dart';

import 'look_test.dart' show loadAppFonts;
import 'shell_test.dart' show ShellHarness, tapId, viewport;

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return ((x > y ? x : y) + .05) / ((x > y ? y : x) + .05);
}

void main() {
  setUpAll(loadAppFonts);

  test('every text and ground pair in the palette reaches 4.5 to 1', () {
    for (final (name, front, ground) in [
      ('ink on paper', Tone.ink, Tone.paper),
      ('quiet on paper', Tone.quiet, Tone.paper),
      ('quiet on sheet', Tone.quiet, Tone.sheet),
      ('quiet on wash', Tone.quiet, Tone.wash),
      ('silk on paper', Tone.silk, Tone.paper),
      ('madder on paper', Tone.madder, Tone.paper),
      ('madder on lit', Tone.madder, Tone.lit),
      ('sheet on silk', Tone.sheet, Tone.silk),
      ('sheet on the woven flower', Tone.sheet, const Color(0xff0a665b)),
      ('zari on silk', Tone.zari, Tone.silk),
      ('sheet on madder', Tone.sheet, Tone.madder),
      ('ink on zari', Tone.ink, Tone.zari),
      ('ink on lit', Tone.ink, Tone.lit),
    ]) {
      expect(contrast(front, ground), greaterThanOrEqualTo(4.5), reason: name);
    }
    expect(contrast(Tone.edge, Tone.paper), greaterThanOrEqualTo(3));
  });

  Future<void> guidelines(WidgetTester t) async {
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(t, meetsGuideline(textContrastGuideline));
  }

  testWidgets('app screens meet target, name and contrast rules', (t) async {
    final handle = t.ensureSemantics();
    viewport(t);
    final h = ShellHarness(multilingual: true);
    await t.pumpWidget(SametamShell(previewApi: h.api));
    await t.pumpAndSettle();
    await guidelines(t);
    for (final id in [
      'guest-preview',
      'nav-settings',
      'nav-library',
      'start-story',
      'text-fallback',
      'answer-heard',
    ]) {
      await tapId(t, id);
      await guidelines(t);
    }
    handle.dispose();
    h.api.dispose();
  });

  for (final size in [
    const Size(320, 568),
    const Size(360, 800),
    const Size(844, 390),
    const Size(820, 1180),
    const Size(1180, 820),
  ]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('every app screen fits $size at $scale', (t) async {
        viewport(t, size: size);
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final h = ShellHarness(multilingual: true);
        await t.pumpWidget(SametamShell(previewApi: h.api));
        await t.pumpAndSettle();
        for (final id in [
          'interface-tamil',
          'guest-preview',
          'nav-settings',
          'nav-library',
          'parent-ml-IN',
          'start-story',
          'text-fallback',
          'answer-heard',
          'next',
        ]) {
          await tapId(t, id);
          expect(t.takeException(), isNull, reason: 'after $id');
        }
        h.api.dispose();
      });
    }
  }

  // Browser checks and screen readers find these controls by identifier.
  testWidgets('every language keeps its identifier', (t) async {
    final handle = t.ensureSemantics();
    viewport(t, size: const Size(390, 1600));
    final h = ShellHarness(multilingual: true);
    await t.pumpWidget(SametamShell(previewApi: h.api));
    await t.pumpAndSettle();
    await tapId(t, 'guest-preview');
    await tapId(t, 'nav-library');
    for (final parent in ParentLanguage.values) {
      expect(
        find.semantics.byPredicate(
          (node) => node.identifier == 'parent-${parent.code}',
        ),
        findsOne,
      );
    }
    handle.dispose();
    h.api.dispose();
  });

  testWidgets('the whole turn works from the keyboard', (t) async {
    viewport(t);
    final h = ShellHarness();
    await t.pumpWidget(SametamShell(previewApi: h.api));
    await t.pumpAndSettle();
    Future<void> press(String id) async {
      final target = find.byKey(ValueKey(id));
      for (int i = 0; i < 40; i++) {
        final node = FocusManager.instance.primaryFocus?.context;
        if (node != null &&
            find
                .descendant(
                  of: target,
                  matching: find.byElementPredicate((e) => e == node),
                )
                .evaluate()
                .isNotEmpty) {
          await t.sendKeyEvent(LogicalKeyboardKey.enter);
          await t.pumpAndSettle();
          return;
        }
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
      }
      fail('Tab never reached $id');
    }

    for (final id in [
      'guest-preview',
      'open-library',
      'start-story',
      'text-fallback',
      'answer-heard',
    ]) {
      await press(id);
    }
    expect(find.byKey(const ValueKey('source-line')), findsOneWidget);
    h.api.dispose();
  });

  testWidgets('reduced motion shows the page with no cloth movement', (
    t,
  ) async {
    viewport(t);
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final h = ShellHarness();
    await t.pumpWidget(SametamShell(previewApi: h.api));
    await t.pumpAndSettle();
    await tapId(t, 'guest-preview');
    await tapId(t, 'nav-library');
    await tapId(t, 'start-story');
    await tapId(t, 'text-fallback');
    await t.tap(find.byKey(const ValueKey('answer-heard')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 20));
    expect(t.getSize(find.byKey(const ValueKey('gathered-cloth'))).height, 92);
    await t.pumpAndSettle();
    h.api.dispose();
  });
}
