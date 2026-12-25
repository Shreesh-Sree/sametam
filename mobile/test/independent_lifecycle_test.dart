import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_reading/api.dart';
import 'package:shared_reading/main.dart';
import 'package:shared_reading/playback.dart';
import 'availability_test.dart' as h;

class Clip implements ReadingPlayback {
  final done = Completer<void>();
  bool audible = false;
  Future<void> get completed => done.future;
  Future<void> start(Uint8List bytes) async {
    audible = true;
  }

  Future<void> retire() async {
    audible = false;
    if (!done.isCompleted) done.complete();
  }
}

void main() {
  for (final disposeBeforeAudio in [true, false]) {
    testWidgets(
      'route removal ' +
          (disposeBeforeAudio
              ? "before audio response"
              : "during audible clip"),
      (t) async {
        h.viewport(t);
        final clip = Clip();
        final audio = Completer<http.Response>();
        final reply = http.Response.bytes(
          [1, 2, 3],
          200,
          headers: {'content-type': 'audio/wav'},
        );
        var played = 0;
        var created = 0;
        if (!disposeBeforeAudio) audio.complete(reply);
        final api = ReadingApi(
          base: 'http://127.0.0.1/api',
          client: MockClient((r) async {
            if (r.url.path.endsWith('/health'))
              return http.Response('{"fixture_audio_available":true}', 200);
            if (r.url.path.contains('/audio/')) return audio.future;
            if (r.url.path.endsWith('/events')) {
              played++;
            }
            return h.question('guest');
          }),
        );
        await t.pumpWidget(
          MaterialApp(
            home: ReadingHome(
              previewApi: api,
              startOnOpen: true,
              previewPlayback: () {
                created++;
                return clip;
              },
            ),
          ),
        );
        await t.pumpAndSettle();
        final listen = h.target('listen-question');
        await t.ensureVisible(listen);
        await t.pumpAndSettle();
        await t.tap(listen);
        await t.pump();
        expect(clip.audible, !disposeBeforeAudio);
        await t.pumpWidget(const MaterialApp(home: SizedBox()));
        if (disposeBeforeAudio) audio.complete(reply);
        await t.pump();
        final lateAudible = clip.audible;
        if (!clip.done.isCompleted) clip.done.complete();
        await t.pumpAndSettle();
        api.dispose();
        expect(lateAudible, false, reason: 'detached reader must never play');
        expect(
          played,
          0,
          reason: 'detached reader must never acknowledge question_played',
        );
        if (disposeBeforeAudio) expect(created, 0);
      },
    );
  }
  testWidgets('detached health result cannot start a fixture POST', (t) async {
    h.viewport(t);
    final health = Completer<http.Response>();
    var starts = 0;
    final api = ReadingApi(
      base: 'http://127.0.0.1/api',
      client: MockClient((r) async {
        if (r.url.path.endsWith('/health')) return health.future;
        if (r.method == 'POST') starts++;
        return h.question('guest');
      }),
    );
    await t.pumpWidget(
      MaterialApp(home: ReadingHome(previewApi: api, startOnOpen: true)),
    );
    await t.pump();
    await t.pumpWidget(const MaterialApp(home: SizedBox()));
    health.complete(http.Response('{"fixture_audio_available":false}', 200));
    await t.pumpAndSettle();
    expect(starts, 0);
    api.dispose();
  });

  testWidgets(
    'detached successful creation retries deletion, never adopts reply',
    (t) async {
      h.viewport(t);
      final created = Completer<http.Response>();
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
          if (r.method == 'POST') starts++;
          return created.future;
        }),
      );
      await t.pumpWidget(
        MaterialApp(home: ReadingHome(previewApi: api, startOnOpen: true)),
      );
      await t.pump();
      expect(starts, 1);
      await t.pumpWidget(const MaterialApp(home: SizedBox()));
      created.complete(h.question('late'));
      await t.pumpAndSettle();
      expect(deleted, ['late', 'late']);
      expect(h.target('listen-question'), findsNothing);
      api.dispose();
    },
  );

  testWidgets('detached event transport failure cannot issue a retry POST', (
    t,
  ) async {
    h.viewport(t);
    final event = Completer<http.Response>();
    var events = 0;
    final api = ReadingApi(
      base: 'http://127.0.0.1/api',
      client: MockClient((r) async {
        if (r.url.path.endsWith('/health'))
          return http.Response('{"fixture_audio_available":false}', 200);
        if (r.url.path.endsWith('/events')) {
          events++;
          return event.future;
        }
        return h.question('guest');
      }),
    );
    await t.pumpWidget(
      MaterialApp(home: ReadingHome(previewApi: api, startOnOpen: true)),
    );
    await t.pumpAndSettle();
    final fallback = h.target('text-fallback');
    await t.ensureVisible(fallback);
    await t.pumpAndSettle();
    await t.tap(fallback);
    await t.pump();
    expect(events, 1);
    await t.pumpWidget(const MaterialApp(home: SizedBox()));
    event.completeError(http.ClientException('offline'));
    await t.pumpAndSettle();
    expect(events, 1);
    api.dispose();
  });
}
