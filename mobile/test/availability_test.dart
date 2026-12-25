import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_reading/api.dart';
import 'package:shared_reading/main.dart';
import 'package:shared_reading/playback.dart';

http.Response question(String id) => http.Response(
  jsonEncode({
    'session_id': id,
    'phase': 'asking',
    'position': 1,
    'turn': {'turn_id': 'turn', 'question': 'मीना ने कितने बीज बोए?'},
  }),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
Finder target(String id) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.identifier == id,
);
Future<void> tapReady(WidgetTester t, String id) async {
  final f = target(id);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void viewport(WidgetTester t) {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  testWidgets(
    'never-resolving fixture POST expires, retry and late cleanup safe',
    (t) async {
      viewport(t);
      final first = Completer<http.Response>();
      var starts = 0;
      final deleted = <String>[];
      final api = ReadingApi(
        base: 'http://127.0.0.1/api',
        client: MockClient((r) async {
          if (r.url.path.endsWith('/health'))
            return http.Response('{"fixture_audio_available":false}', 200);
          if (r.method == 'DELETE') {
            deleted.add(r.url.pathSegments.last);
            return http.Response('', deleted.length == 1 ? 502 : 204);
          }
          if (r.method == 'POST') {
            starts++;
            return starts == 1 ? first.future : question('retry');
          }
          throw StateError('unexpected request');
        }),
      );
      await t.pumpWidget(SametamShell(previewApi: api));
      await t.pumpAndSettle();
      await tapReady(t, 'guest-preview');
      await tapReady(t, 'open-library');
      final start = target('start-story');
      await t.ensureVisible(start);
      await t.pumpAndSettle();
      await t.tap(start);
      await t.pump();
      await t.pump(const Duration(seconds: 9));
      expect(starts, 1);
      expect(find.textContaining('Please try again'), findsNothing);
      expect(target('text-fallback'), findsNothing);
      await t.pump(const Duration(seconds: 1));
      await t.pump();
      expect(find.textContaining('Please try again'), findsOneWidget);
      expect(find.textContaining('Creation was not confirmed'), findsOneWidget);
      await t.pumpAndSettle();
      await t.ensureVisible(target('back-preview'));
      await t.pumpAndSettle();
      expect(target('back-preview').hitTestable(), findsOneWidget);
      await tapReady(t, 'sample');
      expect(starts, 2);
      expect(target('text-fallback'), findsOneWidget);
      first.complete(question('late'));
      await t.pumpAndSettle();
      expect(deleted, ['late', 'late']);
      expect(target('text-fallback'), findsOneWidget);
      await tapReady(t, 'end-session');
      expect(deleted, ['late', 'late', 'retry']);
      expect(target('nav-home'), findsOneWidget);
      api.dispose();
    },
  );
  testWidgets('optional audio GET deadline restores text controls', (t) async {
    viewport(t);
    final stalled = Completer<http.Response>();
    var audioRequests = 0;
    var deletes = 0;
    final api = ReadingApi(
      base: 'http://127.0.0.1/api',
      client: MockClient((r) async {
        if (r.url.path.endsWith('/health'))
          return http.Response('{"fixture_audio_available":true}', 200);
        if (r.url.path.contains('/audio/')) {
          audioRequests++;
          return stalled.future;
        }
        if (r.method == 'DELETE') {
          deletes++;
          return http.Response('', 204);
        }
        return question('guest');
      }),
    );
    await t.pumpWidget(ReadingApp(previewApi: api));
    await t.pumpAndSettle();
    await tapReady(t, 'sample');
    final listen = target('listen-question');
    await t.ensureVisible(listen);
    await t.pumpAndSettle();
    await t.tap(listen);
    await t.pump();
    await t.pump(const Duration(seconds: 10));
    await t.pump();
    expect(audioRequests, 1);
    expect(find.textContaining('Please try again'), findsOneWidget);
    expect(target('text-fallback').hitTestable(), findsOneWidget);
    await t.pumpAndSettle();
    // The timed-out fetch has no authority to play or change phase.
    stalled.complete(http.Response('late', 500));
    await t.pumpAndSettle();
    await tapReady(t, 'end-session');
    expect(deletes, 1);
    api.dispose();
  });
  testWidgets('fixture headers and audio body deadlines signal abort', (
    t,
  ) async {
    var aborts = 0;
    final body = StreamController<List<int>>();
    final api = ReadingApi(
      base: 'http://127.0.0.1/api',
      client: MockClient.streaming((r, _) async {
        final abort = (r as http.Abortable).abortTrigger!;
        if (r.method == 'POST') {
          await abort;
          aborts++;
          throw http.RequestAbortedException();
        }
        unawaited(
          abort.then((_) async {
            aborts++;
            body.addError(http.RequestAbortedException());
            await body.close();
          }),
        );
        return http.StreamedResponse(
          body.stream,
          200,
          headers: {'content-type': 'audio/wav'},
        );
      }),
    );
    final fixture = expectLater(
      api.fixture(),
      throwsA(isA<TimeoutException>()),
    );
    await t.pump(const Duration(seconds: 10));
    await fixture;
    expect(aborts, 1);
    final session = ReadingReply.fromJson(jsonDecode(question('test').body));
    final audio = expectLater(
      api.audio(session, 'question'),
      throwsA(isA<TimeoutException>()),
    );
    await t.pump(const Duration(seconds: 10));
    await audio;
    expect(aborts, 2);
    api.dispose();
  });

  testWidgets('late playback is retired before text fallback can advance', (
    t,
  ) async {
    viewport(t);
    final clip = _DelayedPlayback();
    final api = ReadingApi(
      base: 'http://127.0.0.1/api',
      client: MockClient((r) async {
        if (r.url.path.endsWith('/health'))
          return http.Response('{"fixture_audio_available":true}', 200);
        if (r.url.path.contains('/audio/'))
          return http.Response.bytes(
            [1, 2, 3],
            200,
            headers: {'content-type': 'audio/wav'},
          );
        if (r.method == 'DELETE') return http.Response('', 204);
        return question('guest');
      }),
    );
    await t.pumpWidget(
      MaterialApp(
        home: ReadingHome(
          previewApi: api,
          startOnOpen: true,
          previewPlayback: () => clip,
        ),
      ),
    );
    await t.pumpAndSettle();
    final listen = target('listen-question');
    await t.ensureVisible(listen);
    await t.pumpAndSettle();
    await t.tap(listen);
    await t.pump();
    await t.pump(const Duration(seconds: 5));
    await t.pump();
    expect(clip.retired, true);
    expect(find.textContaining('Please try again'), findsOneWidget);
    expect(target('text-fallback').hitTestable(), findsOneWidget);
    clip.lateStart.complete();
    await t.pumpAndSettle();
    expect(clip.audible, false);
    await tapReady(t, 'end-session');
    api.dispose();
  });

  testWidgets('completed playback advances once and retires the clip', (
    t,
  ) async {
    viewport(t);
    final clip = _DelayedPlayback();
    var played = 0;
    final api = ReadingApi(
      base: 'http://127.0.0.1/api',
      client: MockClient((r) async {
        if (r.url.path.endsWith('/health'))
          return http.Response('{"fixture_audio_available":true}', 200);
        if (r.url.path.contains('/audio/'))
          return http.Response.bytes(
            [1, 2, 3],
            200,
            headers: {'content-type': 'audio/wav'},
          );
        if (r.url.path.endsWith('/events')) {
          expect(jsonDecode(r.body)['kind'], 'question_played');
          played++;
          return http.Response(
            question('guest').body.replaceAll('"asking"', '"waiting"'),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return question('guest');
      }),
    );
    await t.pumpWidget(
      MaterialApp(
        home: ReadingHome(
          previewApi: api,
          startOnOpen: true,
          previewPlayback: () => clip,
        ),
      ),
    );
    await t.pumpAndSettle();
    final listen = target('listen-question');
    await t.ensureVisible(listen);
    await t.pumpAndSettle();
    await t.tap(listen);
    await t.pump();
    clip.lateStart.complete();
    await t.pump();
    expect(played, 0);
    expect(clip.audible, true);
    clip.done.complete();
    await t.pumpAndSettle();
    expect(played, 1);
    expect(clip.retired, true);
    expect(clip.audible, false);
    api.dispose();
  });

  for (final hangs in [false, true]) {
    testWidgets(
      'confirmed DELETE exits despite player.stop ${hangs ? 'hang' : 'failure'}',
      (t) async {
        viewport(t);
        var deletes = 0, stops = 0, exits = 0;
        final pending = Completer<void>();
        final api = ReadingApi(
          base: 'http://127.0.0.1/api',
          client: MockClient((r) async {
            if (r.url.path.endsWith('/health'))
              return http.Response('{"fixture_audio_available":true}', 200);
            if (r.method == 'DELETE') {
              deletes++;
              return http.Response('', 204);
            }
            return question('guest');
          }),
        );
        await t.pumpWidget(
          MaterialApp(
            home: ReadingHome(
              previewApi: api,
              startOnOpen: true,
              onExit: () => exits++,
              previewStopAudio: () {
                stops++;
                return hangs
                    ? pending.future
                    : Future<void>.error(StateError('player stop failed'));
              },
            ),
          ),
        );
        await t.pumpAndSettle();
        final end = target('end-session');
        await t.ensureVisible(end);
        await t.pumpAndSettle();
        await t.tap(end);
        await t.pump();
        await t.pump(const Duration(seconds: 5));
        await t.pump();
        expect(deletes, 1);
        expect(stops, 1);
        expect(exits, 1);
        expect(find.textContaining('Please try again'), findsNothing);
        expect(target('sample'), findsOneWidget);
        if (hangs) {
          pending.complete();
          await t.pumpAndSettle();
          expect(exits, 1);
        }
        api.dispose();
      },
    );
  }
}

class _DelayedPlayback implements ReadingPlayback {
  final lateStart = Completer<void>();
  final done = Completer<void>();
  bool retired = false, audible = false;
  @override
  Future<void> get completed => done.future;
  @override
  Future<void> start(Uint8List bytes) async {
    await lateStart.future;
    audible = !retired;
  }

  @override
  Future<void> retire() async {
    retired = true;
    audible = false;
    if (!done.isCompleted) done.complete();
  }
}
