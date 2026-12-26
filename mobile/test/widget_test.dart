import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_reading/api.dart';
import 'package:shared_reading/main.dart';
import 'package:shared_reading/silk.dart';

const sample = 'नमूना कहानी · Try a sample';
const manual = 'मैंने सवाल पढ़ लिया · I read the question';
const lift = 'साथ में उठाएँ / Lift together';
const advance = 'आगे बढ़ें · Continue together';

class Harness {
  Harness({
    this.audio = false,
    this.failFirst = false,
    this.gate,
    this.firstAnswerGate,
    this.question = 'मीना ने कितने बीज बोए?',
    this.deleteFailure,
  });
  final bool audio, failFirst;
  final String? deleteFailure;
  int deletes = 0;
  final String question;
  final Completer<void>? gate, firstAnswerGate;
  final List<String> requests = [], answerIds = [];
  int position = 1;
  String phase = 'asking';
  late final api = ReadingApi(
    base: 'http://127.0.0.1/api',
    client: MockClient((req) async {
      final path = req.url.path;
      requests.add(path);
      if (req.method == 'DELETE') {
        deletes++;
        if (deletes == 1 && deleteFailure == 'http')
          return http.Response('{}', 502);
        if (deletes == 1 && deleteFailure == 'transport')
          throw http.ClientException('Offline');
        // A lost transport reply may mean the idempotent deletion already
        // succeeded, so retry can legitimately report the session absent.
        return http.Response('', deleteFailure == 'transport' ? 404 : 204);
      }

      if (path.endsWith('/health'))
        return http.Response(
          jsonEncode({'fixture_audio_available': audio}),
          200,
        );
      if (path.endsWith('/events')) {
        final body = jsonDecode(req.body);
        switch (body['kind']) {
          case 'question_played':
            phase = 'waiting';
            break;
          case 'answered':
            answerIds.add(body['event_id']);
            if (failFirst && answerIds.length == 1) {
              if (firstAnswerGate != null) await firstAnswerGate!.future;
              return http.Response('{}', 502);
            }
            if (gate != null) await gate!.future;
            phase = 'revealed';
            break;
          case 'agree':
            if (position == 3) {
              phase = 'done';
            } else {
              position++;
              phase = 'asking';
            }
            break;
        }
      }
      return http.Response(
        jsonEncode({
          'session_id': 'guest',
          'position': position,
          'phase': phase,
          if (phase != 'done')
            'turn': {
              'turn_id': 'turn-$position',
              'question': question,
              'attempt': 0,
            },
          if (phase == 'revealed')
            'reveal': {
              'evidence': 'मीना ने तीन बीज बोए।',
              'source_quote': 'மீனா மூன்று விதைகளை நட்டாள்.',
            },
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
}

Future<void> tapText(WidgetTester t, String text) async {
  final f = find.text(text);
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void viewport(WidgetTester t, {Size size = const Size(390, 844)}) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

void main() {
  test('web semantic navigation does not masquerade as reduced motion', () {
    for (final web in [false, true]) {
      for (final navigation in [false, true]) {
        for (final reduce in [false, true]) {
          expect(
            shouldReduceReadingMotion(
              disableAnimations: reduce,
              accessibleNavigation: navigation,
              isWeb: web,
            ),
            reduce || (!web && navigation),
          );
        }
      }
    }
  });

  WidgetController.hitTestWarningShouldBeFatal = true;
  testWidgets('landing discloses generated voice and no photo controls', (
    t,
  ) async {
    final h = Harness();
    await t.pumpWidget(ReadingApp(previewApi: h.api));
    await t.pumpAndSettle();
    expect(find.textContaining('No speech clips in this copy'), findsOneWidget);
    expect(find.text(sample), findsOneWidget);
    expect(
      find.textContaining('not been independently reviewed'),
      findsOneWidget,
    );
    expect(find.textContaining('AI से बनी हिन्दी आवाज़'), findsOneWidget);
    expect(find.textContaining('स्वतंत्र समीक्षा'), findsOneWidget);
    expect(
      find.textContaining('यह पढ़ने का मूल्यांकन नहीं है।'),
      findsOneWidget,
    );
    expect(find.text('Different languages.\nOne story.'), findsOneWidget);
    expect(find.textContaining('Photograph page'), findsNothing);
    expect(find.textContaining('Choose page'), findsNothing);
    h.api.dispose();
  });
  testWidgets(
    'text-only source completes all three explicit lifts without audio',
    (t) async {
      viewport(t);
      final h = Harness();
      await t.pumpWidget(ReadingApp(previewApi: h.api));
      await tapText(t, sample);
      for (int i = 1; i <= 3; i++) {
        expect(find.byKey(const ValueKey('opaque-cloth')), findsOneWidget);
        expect(find.text('மீனா மூன்று விதைகளை நட்டாள்.'), findsNothing);
        expect(find.byKey(const ValueKey('source-line')), findsNothing);
        expect(find.byKey(const ValueKey('revealed-garden-art')), findsNothing);
        expect(
          find.textContaining('Audio is unavailable in this copy'),
          findsOneWidget,
        );
        expect(find.text('सवाल सुनें · Listen to question'), findsNothing);
        await tapText(t, manual);
        await tapText(t, lift);
        expect(find.text('மீனா மூன்று விதைகளை நட்டாள்.'), findsOneWidget);
        expect(find.text('मीना ने तीन बीज बोए।'), findsOneWidget);
        expect(find.text('पन्ना सुनें · Hear the page'), findsNothing);
        expect(
          find.byKey(const ValueKey('revealed-garden-art')),
          findsOneWidget,
        );
        await tapText(t, advance);
      }
      expect(find.text('You read together today.'), findsOneWidget);
      expect(h.answerIds.length, 3);
      expect(h.requests.where((p) => p.contains('/audio/')), isEmpty);
      h.api.dispose();
    },
  );
  testWidgets(
    'two distinct grip pointers both cross threshold; one request; covered pending',
    (t) async {
      viewport(t);
      final gate = Completer<void>(), h = Harness(gate: gate);
      await t.pumpWidget(ReadingApp(previewApi: h.api));
      await tapText(t, sample);
      await tapText(t, manual);
      final left = find.byKey(const ValueKey('grip-0')),
          right = find.byKey(const ValueKey('grip-1'));
      final first = await t.startGesture(t.getCenter(left), pointer: 11);
      final second = await t.startGesture(t.getCenter(right), pointer: 22);
      await first.moveBy(const Offset(0, -30));
      await t.pump();
      SilkPainter clothPainter() =>
          t
                  .widget<CustomPaint>(
                    find.byKey(const ValueKey('opaque-cloth')),
                  )
                  .painter!
              as SilkPainter;
      expect(clothPainter().leftLift, greaterThan(0));
      expect(clothPainter().rightLift, 0);
      expect(find.text('आप\nYou'), findsOneWidget);
      expect(find.text('बच्चा\nChild'), findsOneWidget);
      expect(h.answerIds, isEmpty);
      await second.moveBy(const Offset(0, -30));
      await t.pump();
      expect(clothPainter().rightLift, greaterThan(0));
      expect(h.answerIds.length, 1);
      expect(find.byKey(const ValueKey('opaque-cloth')), findsOneWidget);
      expect(find.byKey(const ValueKey('source-line')), findsNothing);
      expect(find.byKey(const ValueKey('revealed-garden-art')), findsNothing);
      await first.moveBy(const Offset(0, -40));
      await second.moveBy(const Offset(0, -40));
      await t.pump();
      expect(h.answerIds.length, 1);
      await first.up();
      await second.up();
      await t.pump();
      expect(clothPainter().leftLift, greaterThan(0));
      expect(clothPainter().rightLift, greaterThan(0));
      expect(find.byKey(const ValueKey('revealed-garden-art')), findsNothing);
      gate.complete();
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('source-line')), findsOneWidget);
      expect(find.byKey(const ValueKey('revealed-garden-art')), findsOneWidget);
      expect(h.answerIds.length, 1);
      h.api.dispose();
    },
  );
  testWidgets('cancel grip clears movement; explicit tap remains functional', (
    t,
  ) async {
    viewport(t);
    final h = Harness();
    await t.pumpWidget(ReadingApp(previewApi: h.api));
    await tapText(t, sample);
    await tapText(t, manual);
    final first = await t.startGesture(
      t.getCenter(find.byKey(const ValueKey('grip-0'))),
      pointer: 13,
    );
    final second = await t.startGesture(
      t.getCenter(find.byKey(const ValueKey('grip-1'))),
      pointer: 27,
    );
    await first.moveBy(const Offset(0, -30));
    await t.pump();
    await first.cancel();
    await second.moveBy(const Offset(0, -35));
    await t.pump();
    await second.up();
    expect(h.answerIds, isEmpty);
    expect(find.byKey(const ValueKey('source-line')), findsNothing);
    expect(find.byKey(const ValueKey('revealed-garden-art')), findsNothing);
    await tapText(t, lift);
    expect(h.answerIds.length, 1);
    expect(find.byKey(const ValueKey('source-line')), findsOneWidget);
    expect(find.byKey(const ValueKey('revealed-garden-art')), findsOneWidget);
    h.api.dispose();
  });
  for (final size in [
    const Size(390, 844),
    const Size(568, 320),
    const Size(844, 390),
  ]) {
    testWidgets(
      'delayed 502 releases both grips and new two-touch retries same ID at $size',
      (t) async {
        viewport(t, size: size);
        final firstAnswer = Completer<void>(),
            h = Harness(failFirst: true, firstAnswerGate: firstAnswer);
        await t.pumpWidget(ReadingApp(previewApi: h.api));
        await tapText(t, sample);
        await tapText(t, manual);
        final left = find.byKey(const ValueKey('grip-0')),
            right = find.byKey(const ValueKey('grip-1'));
        await t.ensureVisible(left);
        await t.pumpAndSettle();
        final a = await t.startGesture(t.getCenter(left), pointer: 31),
            b = await t.startGesture(t.getCenter(right), pointer: 32);
        await a.moveBy(const Offset(0, -32));
        await t.pump();
        expect(h.answerIds, isEmpty);
        await b.moveBy(const Offset(0, -32));
        await t.pump();
        expect(h.answerIds, hasLength(1));
        await a.up();
        await b.up();
        await t.pump(const Duration(seconds: 2));
        expect(find.byKey(const ValueKey('source-line')), findsNothing);
        expect(find.byKey(const ValueKey('revealed-garden-art')), findsNothing);
        firstAnswer.complete();
        await t.pumpAndSettle();
        expect(find.textContaining('Please try again'), findsOneWidget);
        expect(find.byKey(const ValueKey('source-line')), findsNothing);
        await t.ensureVisible(left);
        await t.pumpAndSettle();
        final c = await t.startGesture(t.getCenter(left), pointer: 33),
            d = await t.startGesture(t.getCenter(right), pointer: 34);
        await c.moveBy(const Offset(0, -32));
        await t.pump();
        expect(h.answerIds, hasLength(1));
        await d.moveBy(const Offset(0, -32));
        await t.pump();
        expect(h.answerIds, hasLength(2));
        expect(h.answerIds[1], h.answerIds[0]);
        await c.up();
        await d.up();
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('source-line')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('revealed-garden-art')),
          findsOneWidget,
        );
        expect(h.answerIds, hasLength(2));
        expect(t.takeException(), isNull);
        h.api.dispose();
      },
    );
  }
  for (final size in [const Size(568, 320), const Size(844, 390)]) {
    testWidgets(
      '200% reveal failure keeps retry visible after layout at $size',
      (t) async {
        viewport(t, size: size);
        t.view.padding = const FakeViewPadding(top: 24, bottom: 24);
        t.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
        addTearDown(t.view.resetPadding);
        addTearDown(t.view.resetViewPadding);
        t.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final h = Harness(deleteFailure: 'http');
        await t.pumpWidget(ReadingApp(previewApi: h.api));
        await tapText(t, sample);
        await tapText(t, manual);
        await tapText(t, lift);
        final end = 'समाप्त करें और मिटाएँ · End and delete session';
        await tapText(t, end);
        expect(h.deletes, 1);
        final note = find.textContaining('Please try again');
        expect(note, findsOneWidget);
        expect(t.getRect(note).top, greaterThanOrEqualTo(23));
        expect(t.getRect(note).bottom, lessThanOrEqualTo(size.height - 23));
        expect(
          t.getRect(find.text(end)).bottom,
          lessThanOrEqualTo(size.height - 23),
        );
        expect(find.byKey(const ValueKey('source-line')), findsOneWidget);
        await tapText(t, end);
        expect(h.deletes, 2);
        expect(find.text(sample), findsOneWidget);
        expect(t.takeException(), isNull);
        h.api.dispose();
      },
    );
  }
  for (final size in [const Size(568, 320), const Size(844, 390)]) {
    testWidgets(
      '200% failed reveal keeps error and both grip retry controls visible at $size',
      (t) async {
        viewport(t, size: size);
        t.view.padding = const FakeViewPadding(top: 24, bottom: 24);
        t.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
        addTearDown(t.view.resetPadding);
        addTearDown(t.view.resetViewPadding);
        t.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final firstAnswer = Completer<void>(),
            h = Harness(failFirst: true, firstAnswerGate: firstAnswer);
        await t.pumpWidget(ReadingApp(previewApi: h.api));
        await tapText(t, sample);
        await tapText(t, manual);
        final left = find.byKey(const ValueKey('grip-0')),
            right = find.byKey(const ValueKey('grip-1'));
        await t.ensureVisible(left);
        await t.pumpAndSettle();
        final a = await t.startGesture(t.getCenter(left), pointer: 41),
            b = await t.startGesture(t.getCenter(right), pointer: 42);
        await a.moveBy(const Offset(0, -32));
        await t.pump();
        expect(h.answerIds, isEmpty);
        await b.moveBy(const Offset(0, -32));
        await t.pump();
        expect(h.answerIds, hasLength(1));
        await a.up();
        await b.up();
        await t.pump(const Duration(seconds: 2));
        expect(find.byKey(const ValueKey('source-line')), findsNothing);
        firstAnswer.complete();
        await t.pumpAndSettle();
        final note = find.textContaining('Please try again');
        expect(note, findsOneWidget);
        expect(t.getRect(note).top, greaterThanOrEqualTo(23));
        expect(t.getRect(note).bottom, lessThanOrEqualTo(size.height - 23));
        expect(left.hitTestable(), findsOneWidget);
        expect(right.hitTestable(), findsOneWidget);
        expect(find.text(lift).hitTestable(), findsOneWidget);
        expect(find.byKey(const ValueKey('source-line')), findsNothing);
        final c = await t.startGesture(t.getCenter(left), pointer: 43),
            d = await t.startGesture(t.getCenter(right), pointer: 44);
        await c.moveBy(const Offset(0, -32));
        await t.pump();
        expect(h.answerIds, hasLength(1));
        await d.moveBy(const Offset(0, -32));
        await t.pump();
        await c.up();
        await d.up();
        await t.pumpAndSettle();
        expect(h.answerIds, hasLength(2));
        expect(h.answerIds.first, h.answerIds.last);
        expect(find.byKey(const ValueKey('source-line')), findsOneWidget);
        expect(t.takeException(), isNull);
        h.api.dispose();
      },
    );
  }
  testWidgets('failed lift stays covered; retry preserves event identity', (
    t,
  ) async {
    viewport(t);
    final h = Harness(failFirst: true);
    await t.pumpWidget(ReadingApp(previewApi: h.api));
    await tapText(t, sample);
    await tapText(t, manual);
    await tapText(t, lift);
    expect(find.textContaining('Please try again.'), findsOneWidget);
    expect(find.byKey(const ValueKey('opaque-cloth')), findsOneWidget);
    expect(find.byKey(const ValueKey('source-line')), findsNothing);
    expect(find.byKey(const ValueKey('revealed-garden-art')), findsNothing);
    await tapText(t, lift);
    expect(h.answerIds.length, 2);
    expect(h.answerIds[0], h.answerIds[1]);
    expect(find.byKey(const ValueKey('source-line')), findsOneWidget);
    expect(find.byKey(const ValueKey('revealed-garden-art')), findsOneWidget);
    h.api.dispose();
  });
  testWidgets(
    'reduced motion uses 92px gathered header without geometry motion',
    (t) async {
      viewport(t);
      t.binding.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        t.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final h = Harness();
      await t.pumpWidget(ReadingApp(previewApi: h.api));
      await tapText(t, sample);
      await tapText(t, manual);
      await tapText(t, lift);
      expect(
        t.getSize(find.byKey(const ValueKey('gathered-cloth'))).height,
        92,
      );
      h.api.dispose();
    },
  );
  testWidgets(
    'small viewport keeps lift visible and large enough; no overflow',
    (t) async {
      viewport(t, size: const Size(320, 568));
      final h = Harness();
      await t.pumpWidget(ReadingApp(previewApi: h.api));
      await tapText(t, sample);
      await t.ensureVisible(find.text(lift));
      await t.pumpAndSettle();
      expect(t.getRect(find.text(lift)).bottom, lessThanOrEqualTo(568));
      await tapText(t, manual);
      expect(h.phase, 'waiting');
      await t.ensureVisible(find.text(lift));
      await t.pumpAndSettle();
      expect(t.getRect(find.text(lift)).bottom, lessThanOrEqualTo(568));
      await tapText(t, lift);
      expect(find.byKey(const ValueKey('source-line')), findsOneWidget);
      expect(find.byKey(const ValueKey('revealed-garden-art')), findsOneWidget);
      expect(t.takeException(), isNull);
      h.api.dispose();
    },
  );
  testWidgets('large viewport keeps manual and lift accessible', (t) async {
    viewport(t, size: const Size(768, 1024));
    final h = Harness();
    await t.pumpWidget(ReadingApp(previewApi: h.api));
    await tapText(t, sample);
    await tapText(t, manual);
    expect(h.phase, 'waiting');
    expect(t.getRect(find.text(lift)).bottom, lessThan(1024));
    await tapText(t, lift);
    expect(find.byKey(const ValueKey('source-line')), findsOneWidget);
    expect(find.byKey(const ValueKey('revealed-garden-art')), findsOneWidget);
    expect(t.takeException(), isNull);
    h.api.dispose();
  });
  for (final size in [const Size(390, 844), const Size(320, 568)]) {
    testWidgets(
      '200% text: full question scrolls, all reading actions reachable at $size',
      (t) async {
        viewport(t, size: size);
        t.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final semantics = t.ensureSemantics();
        final gate = Completer<void>(),
            h = Harness(
              gate: gate,
              question: 'बारिश के बाद मीना ने क्या नहीं किया?',
            );
        await t.pumpWidget(ReadingApp(previewApi: h.api));
        await tapText(t, sample);
        final cloth = find.byKey(const ValueKey('scrollable-cloth'));
        final question = find.text(h.question);
        expect(cloth, findsOneWidget);
        final scrollable = find.descendant(
          of: cloth,
          matching: find.byType(Scrollable),
        );
        final position = t.state<ScrollableState>(scrollable).position;
        expect(position.maxScrollExtent, greaterThan(0));
        await Scrollable.ensureVisible(t.element(question), alignment: 0);
        await t.pumpAndSettle();
        expect(t.getRect(question).top, inInclusiveRange(-1.0, size.height));
        await Scrollable.ensureVisible(t.element(question), alignment: 1);
        await t.pumpAndSettle();
        expect(
          t.getRect(question).bottom,
          inInclusiveRange(0.0, size.height + 1),
        );
        expect(find.byKey(const ValueKey('opaque-cloth')), findsOneWidget);
        expect(find.byKey(const ValueKey('source-line')), findsNothing);
        expect(find.byKey(const ValueKey('revealed-garden-art')), findsNothing);
        expect(find.bySemanticsLabel('Left grip'), findsNothing);
        expect(find.bySemanticsLabel('Right grip'), findsNothing);
        await tapText(t, manual);
        expect(h.phase, 'waiting');
        expect(find.bySemanticsLabel(lift), findsOneWidget);
        await t.ensureVisible(find.text(lift));
        await t.tap(find.text(lift));
        await t.pump();
        expect(h.answerIds, hasLength(1));
        expect(find.byKey(const ValueKey('opaque-cloth')), findsOneWidget);
        expect(find.byKey(const ValueKey('source-line')), findsNothing);
        expect(find.byKey(const ValueKey('revealed-garden-art')), findsNothing);
        expect(find.text('மீனா மூன்று விதைகளை நட்டாள்.'), findsNothing);
        gate.complete();
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('source-line')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('revealed-garden-art')),
          findsOneWidget,
        );
        await tapText(t, advance);
        expect(h.position, 2);
        await tapText(t, manual);
        final skip = find.text('छोड़ें · Skip');
        await t.ensureVisible(skip);
        await t.pumpAndSettle();
        expect(skip.hitTestable(), findsOneWidget);
        final delete = find.text('मिटाएँ / End & delete');
        await t.ensureVisible(delete);
        await t.pumpAndSettle();
        expect(delete.hitTestable(), findsOneWidget);
        await t.tap(delete);
        await t.pumpAndSettle();
        expect(find.text(sample), findsOneWidget);
        expect(t.takeException(), isNull);
        semantics.dispose();
        h.api.dispose();
      },
    );
  }
  testWidgets(
    '568x320 landscape with safe insets keeps whole cloth navigable',
    (t) async {
      viewport(t, size: const Size(568, 320));
      t.view.padding = const FakeViewPadding(top: 24, bottom: 24);
      t.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
      addTearDown(t.view.resetPadding);
      addTearDown(t.view.resetViewPadding);
      final h = Harness();
      await t.pumpWidget(ReadingApp(previewApi: h.api));
      await tapText(t, sample);
      expect(t.takeException(), isNull);
      final cloth = find.byKey(const ValueKey('scrollable-cloth'));
      expect(cloth, findsOneWidget);
      final q = find.text('मीना ने कितने बीज बोए?');
      final scrollable = find.descendant(
        of: cloth,
        matching: find.byType(Scrollable),
      );
      expect(
        t.state<ScrollableState>(scrollable).position.maxScrollExtent,
        greaterThan(0),
      );
      await Scrollable.ensureVisible(t.element(q), alignment: 0);
      await t.pumpAndSettle();
      expect(t.getRect(q).top, inInclusiveRange(23.0, 296.0));
      await Scrollable.ensureVisible(t.element(q), alignment: 1);
      await t.pumpAndSettle();
      expect(t.getRect(q).bottom, inInclusiveRange(24.0, 297.0));
      expect(find.byKey(const ValueKey('source-line')), findsNothing);
      expect(find.text('மீனா மூன்று விதைகளை நட்டாள்.'), findsNothing);
      await tapText(t, manual);
      expect(find.byKey(const ValueKey('source-line')), findsNothing);
      await tapText(t, lift);
      expect(h.answerIds, hasLength(1));
      expect(find.text('மீனா மூன்று விதைகளை நட்டாள்.'), findsOneWidget);
      await tapText(t, 'समाप्त करें और मिटाएँ · End and delete session');
      expect(h.deletes, 1);
      expect(find.text(sample), findsOneWidget);
      expect(t.takeException(), isNull);
      h.api.dispose();
    },
  );
  for (final size in [
    const Size(390, 844),
    const Size(568, 320),
    const Size(844, 390),
  ]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets(
        'two touch arbitration at $size scale $scale, no single-finger reveal',
        (t) async {
          viewport(t, size: size);
          if (size.width > size.height) {
            t.view.padding = const FakeViewPadding(top: 24, bottom: 24);
            t.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
            addTearDown(t.view.resetPadding);
            addTearDown(t.view.resetViewPadding);
          }
          t.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          final gate = Completer<void>(), h = Harness(gate: gate);
          await t.pumpWidget(ReadingApp(previewApi: h.api));
          await tapText(t, sample);
          await tapText(t, manual);
          final left = find.byKey(const ValueKey('grip-0')),
              right = find.byKey(const ValueKey('grip-1'));
          await t.ensureVisible(left);
          await t.pumpAndSettle();
          expect(left.hitTestable(), findsOneWidget);
          expect(right.hitTestable(), findsOneWidget);
          final whole = find.byKey(const ValueKey('scrollable-cloth'));
          if (whole.evaluate().isNotEmpty) {
            final sv = find.descendant(
              of: whole,
              matching: find.byType(Scrollable),
            );
            final position = t.state<ScrollableState>(sv).position;
            final before = position.pixels;
            // If fitted multilingual content now fits entirely, the scroll
            // view has no movement to test; all controls must be reachable.
            if (position.maxScrollExtent > 1) {
              final canScrollUp = before > position.maxScrollExtent / 2;
              // Start on cloth beside, not inside, the grip's hit target.
              await t.dragFrom(
                Offset(t.getRect(whole).left + 5, t.getCenter(left).dy),
                Offset(0, canScrollUp ? 45 : -45),
              );
              await t.pumpAndSettle();
              expect((position.pixels - before).abs(), greaterThan(1));
            } else {
              expect(
                find
                    .byWidgetPredicate(
                      (w) =>
                          w is Semantics &&
                          w.properties.identifier == 'end-session',
                    )
                    .hitTestable(),
                findsOneWidget,
              );
            }
            expect(h.answerIds, isEmpty);
            await t.ensureVisible(left);
            await t.pumpAndSettle();
          }

          final first = await t.startGesture(t.getCenter(left), pointer: 11);
          await first.moveBy(const Offset(0, -32));
          await t.pump();
          expect(h.answerIds, isEmpty);
          expect(find.byKey(const ValueKey('source-line')), findsNothing);
          await first.up();
          await t.pumpAndSettle();
          await t.ensureVisible(left);
          await t.pumpAndSettle();
          final a = await t.startGesture(t.getCenter(left), pointer: 12);
          final b = await t.startGesture(t.getCenter(right), pointer: 21);
          await a.moveBy(const Offset(0, -32));
          await t.pump();
          expect(h.answerIds, isEmpty);
          await a.cancel();
          await b.moveBy(const Offset(0, -34));
          await b.up();
          await t.pumpAndSettle();
          expect(h.answerIds, isEmpty);
          expect(find.byKey(const ValueKey('source-line')), findsNothing);
          await t.ensureVisible(left);
          await t.pumpAndSettle();
          final c = await t.startGesture(t.getCenter(left), pointer: 15);
          final d = await t.startGesture(t.getCenter(right), pointer: 25);
          await c.moveBy(const Offset(0, -32));
          await t.pump();
          expect(h.answerIds, isEmpty);
          await d.moveBy(const Offset(0, -32));
          await t.pump();
          expect(h.answerIds, hasLength(1));
          expect(find.byKey(const ValueKey('source-line')), findsNothing);
          await c.moveBy(const Offset(0, -20));
          await d.moveBy(const Offset(0, -20));
          await t.pump();
          expect(h.answerIds, hasLength(1));
          await c.up();
          await d.up();
          gate.complete();
          await t.pumpAndSettle();
          expect(find.byKey(const ValueKey('source-line')), findsOneWidget);
          expect(h.answerIds, hasLength(1));
          expect(t.takeException(), isNull);
          h.api.dispose();
        },
      );
    }
  }
  testWidgets('failed reveal deletion shows retry adjacent to end button', (
    t,
  ) async {
    viewport(t, size: const Size(568, 320));
    final h = Harness(deleteFailure: 'http');
    await t.pumpWidget(ReadingApp(previewApi: h.api));
    await tapText(t, sample);
    await tapText(t, manual);
    await tapText(t, lift);
    final end = 'समाप्त करें और मिटाएँ · End and delete session';
    await tapText(t, end);
    expect(h.deletes, 1);
    final note = find.textContaining('Please try again');
    expect(note, findsOneWidget);
    expect(note.hitTestable(), findsOneWidget);
    expect(t.getRect(note).top, greaterThanOrEqualTo(0));
    expect(
      t.getRect(find.text(end)).top - t.getRect(note).bottom,
      lessThanOrEqualTo(35),
    );
    expect(
      t.getRect(note).bottom,
      lessThanOrEqualTo(t.getRect(find.text(end)).top),
    );
    expect(find.byKey(const ValueKey('source-line')), findsOneWidget);
    await tapText(t, end);
    expect(h.deletes, 2);
    expect(h.requests.where((p) => p.endsWith('/sessions')), hasLength(1));
    expect(find.text(sample), findsOneWidget);
    h.api.dispose();
  });
  for (final failure in ['http', 'transport']) {
    testWidgets(
      'completion delete $failure failure stays visible and retry succeeds',
      (t) async {
        viewport(t);
        final h = Harness(deleteFailure: failure);
        await t.pumpWidget(ReadingApp(previewApi: h.api));
        await tapText(t, sample);
        for (int n = 0; n < 3; n++) {
          await tapText(t, manual);
          await tapText(t, lift);
          await tapText(t, advance);
        }
        final done = 'नई कहानी · Another story';
        await tapText(t, done);
        expect(h.deletes, 1);
        expect(h.requests.where((p) => p.endsWith('/sessions')), hasLength(1));
        expect(find.text(done), findsOneWidget);
        expect(find.textContaining('Please try again'), findsOneWidget);
        expect(find.text(sample), findsNothing);
        await tapText(t, done);
        expect(h.deletes, 2);
        expect(h.requests.where((p) => p.endsWith('/sessions')), hasLength(1));
        expect(find.text(sample), findsOneWidget);
        expect(find.textContaining('Please try again'), findsNothing);
        h.api.dispose();
      },
    );
  }
  testWidgets(
    'complete separately supplied audio set offers playback controls',
    (t) async {
      viewport(t);
      final h = Harness(audio: true);
      await t.pumpWidget(ReadingApp(previewApi: h.api));
      await t.pumpAndSettle();
      expect(
        find.textContaining('Prepared speech is available in this copy'),
        findsOneWidget,
      );
      expect(find.textContaining('No speech clips in this copy'), findsNothing);
      await tapText(t, sample);
      expect(find.text('सवाल सुनें · Listen to question'), findsOneWidget);
      expect(
        find.textContaining('Audio is unavailable in this copy'),
        findsNothing,
      );
      await tapText(t, manual);
      await tapText(t, lift);
      expect(find.text('पन्ना सुनें · Hear the page'), findsOneWidget);
      h.api.dispose();
    },
  );
}
