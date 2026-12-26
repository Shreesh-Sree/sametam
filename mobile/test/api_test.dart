import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_reading/api.dart';

void main() {
  test('pre-reveal parser discards accidental evidence', () {
    final reply = ReadingReply.fromJson({
      'session_id': 's',
      'phase': 'asking',
      'position': 1,
      'turn': {'turn_id': 't', 'question': 'What happened?'},
      'reveal': {'evidence': 'hidden'},
    });
    expect(reply.reveal, isNull);
  });
  test('reveal is available only at its stage', () {
    final reply = ReadingReply.fromJson({
      'session_id': 's',
      'phase': 'revealed',
      'position': 1,
      'turn': {'turn_id': 't'},
      'reveal': {'evidence': 'source'},
    });
    expect(reply.reveal?['evidence'], 'source');
  });
  test('server language allowlist does not enable unmapped locale', () async {
    final api = ReadingApi(
      base: 'http://127.0.0.1/api',
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'fixture_parent_languages': ['te-IN', 'xx-IN', 'as-IN'],
          }),
          200,
        ),
      ),
    );
    expect(await api.fixtureLanguages(), {ParentLanguage.telugu});
    api.dispose();
  });
  test('capability snapshot is one request, filters unknown codes and distinguishes unavailable from legacy Hindi', () async {
    var calls = 0;
    final api = ReadingApi(
      base: 'http://127.0.0.1/api',
      client: MockClient((_) async {
        calls++;
        if (calls == 1) return http.Response('', 503);
        if (calls == 2)
          return http.Response(
            jsonEncode({
              'fixture_audio_available': false,
              'fixture_parent_languages': ['te-IN', 'xx-IN'],
              'auth_enabled': true,
              'auth_provider': 'google',
            }),
            200,
          );
        if (calls == 3)
          return http.Response(
            jsonEncode({'fixture_audio_available': false}),
            200,
          );
        return http.Response(
          jsonEncode({
            'fixture_audio_available': false,
            'fixture_parent_languages': switch (calls) {
              4 => 'bad',
              5 => null,
              _ => <String>[],
            },
          }),
          200,
        );
      }),
    );
    expect(await api.previewCapabilities(), isNull);
    final result = await api.previewCapabilities();
    expect(result?.parents, {ParentLanguage.telugu});
    expect(result?.audioAvailable, isFalse);
    expect(result?.googleConfigured, isTrue);
    expect(calls, 2);
    expect((await api.previewCapabilities())?.parents, {ParentLanguage.hindi});
    expect(await api.previewCapabilities(), isNull);
    expect(await api.previewCapabilities(), isNull);
    expect((await api.previewCapabilities())?.parents, isEmpty);
    expect(calls, 6);
    api.dispose();
  });
  test('non-Hindi fixture rejects missing or mismatched language', () async {
    for (final field in [null, 'hi-IN']) {
      final api = ReadingApi(
        base: 'http://127.0.0.1/api',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'session_id': 's',
              'phase': 'asking',
              'position': 1,
              'parent_lang': field,
              'turn': {'turn_id': 't'},
            }),
            200,
          ),
        ),
      );
      await expectLater(
        api.fixture(parent: ParentLanguage.telugu),
        throwsStateError,
      );
      api.dispose();
    }
  });
  test(
    'non-Hindi audio capability check does not probe even when Hindi clips exist',
    () async {
      var requests = 0;
      final api = ReadingApi(
        base: 'http://127.0.0.1/api',
        client: MockClient((_) async {
          requests++;
          return http.Response(
            jsonEncode({'fixture_audio_available': true}),
            200,
          );
        }),
      );
      expect(
        await api.fixtureAudioAvailable(parent: ParentLanguage.kannada),
        isFalse,
      );
      expect(requests, 0);
      api.dispose();
    },
  );
}
