import 'dart:convert';
import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

class ReadingReply {
  final String sessionId, phase;
  final int position;
  final Map<String, dynamic>? turn, reveal;
  ReadingReply.fromJson(Map<String, dynamic> json)
    : sessionId = json['session_id'] as String,
      phase = json['phase'] as String,
      position = json['position'] as int,
      turn = json['turn'] as Map<String, dynamic>?,
      reveal = json['phase'] == 'revealed'
          ? json['reveal'] as Map<String, dynamic>?
          : null;
  String? get turnId => turn?['turn_id'] as String?;
}

class ReadingApi {
  final http.Client client;
  final String base;
  final Map<String, String> _pendingEvents = {};
  ReadingApi({http.Client? client, required this.base})
    : client = client ?? http.Client();
  Uri _uri(String path) => Uri.parse('$base$path');
  ReadingReply _reply(http.Response response) {
    if (response.statusCode != 200) {
      throw StateError('Request unavailable (${response.statusCode})');
    }
    return ReadingReply.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<bool> fixtureAudioAvailable() async {
    try {
      final response = await client
          .get(_uri('/health'))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) return false;
      final json = jsonDecode(response.body);
      return json is Map && json['fixture_audio_available'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> googleAuthConfigured() async {
    try {
      final response = await client
          .get(_uri('/health'))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) return false;
      final content = jsonDecode(response.body);
      return content is Map &&
          content['auth_enabled'] == true &&
          content['auth_provider'] == 'google';
    } catch (_) {
      return false;
    }
  }

  Future<ReadingReply> fixture() async {
    final pending = client.post(
      _uri('/sessions'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'fixture_id': 'garden',
        'page_lang': 'ta-IN',
        'parent_lang': 'hi-IN',
      }),
    );
    try {
      return _reply(await pending.timeout(const Duration(seconds: 10)));
    } on TimeoutException {
      // A timed-out creation may still complete server-side. If its reply
      // arrives, retire that abandoned session without delaying the UI or
      // applying its stale state. DELETE itself has a bounded deadline.
      unawaited(
        pending.then<void>((response) async {
          try {
            await delete(_reply(response));
          } catch (_) {
            // No session can be recovered from malformed/failed responses.
          }
        }, onError: (Object _, StackTrace __) {}),
      );
      rethrow;
    }
  }

  Future<ReadingReply> current(ReadingReply session) async => _reply(
    await client
        .get(_uri('/sessions/${session.sessionId}'))
        .timeout(const Duration(seconds: 10)),
  );
  Future<ReadingReply> event(
    ReadingReply session,
    String kind, {
    String? eventId,
  }) async {
    final key = '${session.sessionId}:${session.turnId}:$kind';
    final id =
        eventId ?? _pendingEvents.putIfAbsent(key, () => const Uuid().v4());
    final body = jsonEncode({
      'event_id': id,
      'turn_id': session.turnId,
      'kind': kind,
    });
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final response = await client
            .post(
              _uri('/sessions/${session.sessionId}/events'),
              headers: {'Content-Type': 'application/json'},
              body: body,
            )
            .timeout(const Duration(seconds: 10));
        final result = response.statusCode == 409
            ? await current(session)
            : _reply(response);
        _pendingEvents.remove(key);
        return result;
      } on TimeoutException {
        if (attempt == 1) rethrow;
      } on http.ClientException {
        if (attempt == 1) rethrow;
      }
    }
    throw StateError('Request unavailable');
  }

  Future<Uint8List> audio(ReadingReply session, String kind) async {
    if (kind == 'evidence' && session.phase != 'revealed')
      throw StateError('Wait until reveal');
    final response = await client
        .get(
          _uri(
            '/sessions/${session.sessionId}/turns/${session.turnId}/audio/$kind',
          ),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200 ||
        !(response.headers['content-type'] ?? '').startsWith('audio/')) {
      throw StateError('Audio unavailable');
    }
    return response.bodyBytes;
  }

  Future<void> delete(ReadingReply session) async {
    final response = await client
        .delete(_uri('/sessions/${session.sessionId}'))
        .timeout(const Duration(seconds: 10));
    if (![200, 204, 404].contains(response.statusCode))
      throw StateError('Session deletion unavailable');
  }

  void dispose() {
    _pendingEvents.clear();
    client.close();
  }
}
