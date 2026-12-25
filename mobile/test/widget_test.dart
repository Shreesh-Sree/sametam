import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_reading/api.dart';
import 'package:shared_reading/main.dart';

const sample = 'नमूना कहानी · Try a sample';
const manual = 'मैंने सवाल पढ़ लिया · I read the question';
const lift = 'साथ में उठाएँ / Lift together';
const advance = 'आगे बढ़ें · Continue together';

class Harness {
  Harness({this.audio = false, this.failFirst = false, this.gate});
  final bool audio, failFirst;
  final Completer<void>? gate;
  final List<String> requests = [], answerIds = [];
  int position = 1;
  String phase = 'asking';
  late final api = ReadingApi(
    base: 'http://127.0.0.1/api',
    client: MockClient((req) async {
      final path = req.url.path;
      requests.add(path);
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
            if (failFirst && answerIds.length == 1)
              return http.Response('{}', 502);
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
              'question': 'मीना ने कितने बीज बोए?',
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
      expect(h.answerIds, isEmpty);
      await second.moveBy(const Offset(0, -30));
      await t.pump();
      expect(h.answerIds.length, 1);
      expect(find.byKey(const ValueKey('opaque-cloth')), findsOneWidget);
      expect(find.byKey(const ValueKey('source-line')), findsNothing);
      await first.moveBy(const Offset(0, -40));
      await second.moveBy(const Offset(0, -40));
      await t.pump();
      expect(h.answerIds.length, 1);
      await first.up();
      await second.up();
      gate.complete();
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('source-line')), findsOneWidget);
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
    await tapText(t, lift);
    expect(h.answerIds.length, 1);
    expect(find.byKey(const ValueKey('source-line')), findsOneWidget);
    h.api.dispose();
  });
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
    await tapText(t, lift);
    expect(h.answerIds.length, 2);
    expect(h.answerIds[0], h.answerIds[1]);
    expect(find.byKey(const ValueKey('source-line')), findsOneWidget);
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
      expect(t.getRect(find.text(lift)).bottom, lessThan(568));
      await tapText(t, manual);
      expect(h.phase, 'waiting');
      expect(t.getRect(find.text(lift)).bottom, lessThan(568));
      await tapText(t, lift);
      expect(find.byKey(const ValueKey('source-line')), findsOneWidget);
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
    expect(t.takeException(), isNull);
    h.api.dispose();
  });
  testWidgets('complete separately supplied audio set offers playback controls', (t) async {
    viewport(t);
    final h = Harness(audio: true);
    await t.pumpWidget(ReadingApp(previewApi: h.api));
    await t.pumpAndSettle();
    expect(find.textContaining('Prepared speech is available in this copy'), findsOneWidget);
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
  });
}
