@TestOn('vm')
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_reading/api.dart';
import 'package:shared_reading/main.dart';
import 'package:shared_reading/playback_native.dart';
import 'availability_test.dart' as h;
import 'playback_native_test.dart' as n;

void main() {
  testWidgets('failed native cleanup cannot be overwritten by next Listen', (
    t,
  ) async {
    h.viewport(t);
    final first = n.FakeNativeClip()..finished.complete();
    final next = n.FakeNativeClip()..finished.complete();
    final failure = StateError('stop failed before terminal mark');
    first.disposeActions.addAll(
      List.generate(
        4,
        (_) =>
            () async => throw failure,
      ),
    );
    int allocations = 0, requests = 0, played = 0, deletes = 0;
    final api = ReadingApi(
      base: 'http://127.0.0.1/api',
      client: MockClient((r) async {
        if (r.url.path.endsWith('/health')) {
          return http.Response('{"fixture_audio_available":true}', 200);
        }
        if (r.url.path.contains('/audio/')) {
          requests++;
          return http.Response.bytes(
            [1, 2, 3],
            200,
            headers: {'content-type': 'audio/wav'},
          );
        }
        if (r.url.path.endsWith('/events')) {
          expect(jsonDecode(r.body)['kind'], 'question_played');
          played++;
          return http.Response(
            h.question('guest').body.replaceAll('"asking"', '"waiting"'),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (r.method == 'DELETE') {
          deletes++;
          return http.Response('', 204);
        }
        return h.question('guest');
      }),
    );
    await t.pumpWidget(
      MaterialApp(
        home: ReadingHome(
          previewApi: api,
          startOnOpen: true,
          previewPlayback: () =>
              NativeReadingPlayback(allocations++ == 0 ? first : next),
        ),
      ),
    );
    await t.pumpAndSettle();
    await h.tapReady(t, 'listen-question');
    expect(allocations, 1);
    expect(requests, 1);
    expect(first.operations.where((e) => e == 'dispose').length, 2);
    expect(find.textContaining('Please try again'), findsOneWidget);
    await h.tapReady(t, 'listen-question');
    expect(allocations, 1, reason: 'retry must not overwrite previous player');
    expect(requests, 1, reason: 'do not fetch replacement clip before cleanup');
    expect(first.operations.where((e) => e == 'dispose').length, 4);
    expect(played, 0);
    await h.tapReady(t, 'listen-question');
    expect(first.operations.where((e) => e == 'dispose').length, 5);
    expect(allocations, 2);
    expect(requests, 2);
    expect(played, 1);
    expect(next.operations, ['playMuted', 'unmute', 'dispose']);
    await h.tapReady(t, 'end-session');
    expect(deletes, 1);
    api.dispose();
  });

  for (final end in [true, false]) {
    testWidgets(
      'retained failed native clip is retried on ${end ? "End" : "route disposal"}',
      (t) async {
        h.viewport(t);
        final first = n.FakeNativeClip()..finished.complete();
        final failure = StateError('native player release failed');
        first.disposeActions.addAll([
          () async => throw failure,
          () async => throw failure,
        ]);
        int allocations = 0, deletes = 0;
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
            if (r.method == 'DELETE') {
              deletes++;
              return http.Response('', 204);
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
                allocations++;
                return NativeReadingPlayback(first);
              },
            ),
          ),
        );
        await t.pumpAndSettle();
        await h.tapReady(t, 'listen-question');
        expect(first.operations.where((e) => e == 'dispose').length, 2);
        if (end) {
          await h.tapReady(t, 'end-session');
          expect(deletes, 1);
          expect(find.textContaining('Please try again'), findsNothing);
        } else {
          await t.pumpWidget(const MaterialApp(home: SizedBox()));
          await t.pumpAndSettle();
        }
        expect(allocations, 1);
        expect(first.operations.where((e) => e == 'dispose').length, 3);
        api.dispose();
      },
    );
  }
}
