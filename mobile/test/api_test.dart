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
