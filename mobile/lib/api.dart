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

  final _activeRequests = <Completer<void>>{};
  bool _disposed = false;

  /// Applies to response headers and body consumption. Supported clients
  /// cancel network I/O when the trigger completes (http 1.7).
  Future<http.Response> _request(
    String method,
    String path,
    Duration deadline, {
    String? body,
    Future<void> Function(http.Response)? lateReply,
  }) async {
    if (_disposed) throw StateError('Client closed');
    final abort = Completer<void>();
    _activeRequests.add(abort);
    final request = http.AbortableRequest(
      method,
      _uri(path),
      abortTrigger: abort.future,
    );
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = body;
    }
    final pending = client.send(request).then(http.Response.fromStream);
    try {
      return await pending.timeout(
        deadline,
        onTimeout: () {
          if (!abort.isCompleted) abort.complete();
          throw TimeoutException('Request deadline exceeded', deadline);
        },
      );
    } on TimeoutException {
      // A client may deliver a completed reply despite cancellation. Never
      // adopt that stale session; make a bounded retirement attempt instead.
      if (lateReply != null) {
        unawaited(
          pending.then<void>((response) async {
            try {
              await lateReply(response);
            } catch (_) {}
          }, onError: (Object _, StackTrace __) {}),
        );
      }
      rethrow;
    } finally {
      _activeRequests.remove(abort);
    }
  }

  Future<bool> fixtureAudioAvailable() async {
    try {
      final response = await _request(
        'GET',
        '/health',
        const Duration(seconds: 5),
      );
      if (response.statusCode != 200) return false;
      final json = jsonDecode(response.body);
      return json is Map && json['fixture_audio_available'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> googleAuthConfigured() async {
    try {
      final response = await _request(
        'GET',
        '/health',
        const Duration(seconds: 5),
      );
      if (response.statusCode != 200) return false;
      final content = jsonDecode(response.body);
      return content is Map &&
          content['auth_enabled'] == true &&
          content['auth_provider'] == 'google';
    } catch (_) {
      return false;
    }
  }

  Future<ReadingReply> fixture() async => _reply(
    await _request(
      'POST',
      '/sessions',
      const Duration(seconds: 10),
      body: jsonEncode({
        'fixture_id': 'garden',
        'page_lang': 'ta-IN',
        'parent_lang': 'hi-IN',
      }),
      lateReply: (response) => retireAbandoned(_reply(response)),
    ),
  );

  /// Shared by timeout-race and detached-reader cleanup. If the connection
  /// is closed or deletion cannot be confirmed, server expiry is the fallback.
  Future<void> retireAbandoned(ReadingReply session) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        await delete(session);
        return;
      } catch (_) {}
    }
  }

  Future<ReadingReply> current(ReadingReply session) async => _reply(
    await _request(
      'GET',
      '/sessions/${session.sessionId}',
      const Duration(seconds: 10),
    ),
  );
  Future<ReadingReply> event(
    ReadingReply session,
    String kind, {
    String? eventId,
    bool Function()? shouldContinue,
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
      if (shouldContinue != null && !shouldContinue()) {
        _pendingEvents.remove(key);
        throw StateError('Reader no longer active');
      }
      try {
        final response = await _request(
          'POST',
          '/sessions/${session.sessionId}/events',
          const Duration(seconds: 10),
          body: body,
        );
        if (shouldContinue != null && !shouldContinue()) {
          _pendingEvents.remove(key);
          throw StateError('Reader no longer active');
        }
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
    final response = await _request(
      'GET',
      '/sessions/${session.sessionId}/turns/${session.turnId}/audio/$kind',
      const Duration(seconds: 10),
    );
    if (response.statusCode != 200 ||
        !(response.headers['content-type'] ?? '').startsWith('audio/')) {
      throw StateError('Audio unavailable');
    }
    return response.bodyBytes;
  }

  Future<void> delete(ReadingReply session) async {
    final response = await _request(
      'DELETE',
      '/sessions/${session.sessionId}',
      const Duration(seconds: 10),
    );
    if (![200, 204, 404].contains(response.statusCode))
      throw StateError('Session deletion unavailable');
  }

  void dispose() {
    _disposed = true;
    for (final abort in _activeRequests) {
      if (!abort.isCompleted) abort.complete();
    }
    _activeRequests.clear();
    _pendingEvents.clear();
    client.close();
  }
}
