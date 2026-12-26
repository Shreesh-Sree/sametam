import 'dart:convert';
import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

enum ParentLanguage {
  hindi('hi-IN', 'Hindi · हिन्दी', 'NotoSansDevanagari'),
  tamil('ta-IN', 'Tamil · தமிழ்', 'NotoSansTamil'),
  telugu('te-IN', 'Telugu · తెలుగు', 'NotoSansTelugu'),
  malayalam('ml-IN', 'Malayalam · മലയാളം', 'NotoSansMalayalam'),
  kannada('kn-IN', 'Kannada · ಕನ್ನಡ', 'NotoSansKannada'),
  bengali('bn-IN', 'Bengali · বাংলা', 'NotoSansBengali'),
  marathi('mr-IN', 'Marathi · मराठी', 'NotoSansDevanagari'),
  gujarati('gu-IN', 'Gujarati · ગુજરાતી', 'NotoSansGujarati'),
  punjabi('pa-IN', 'Punjabi · ਪੰਜਾਬੀ', 'NotoSansGurmukhi'),
  odia('or-IN', 'Odia · ଓଡ଼ିଆ', 'NotoSansOriya');

  const ParentLanguage(this.code, this.label, this.font);
  final String code, label, font;
  String get englishName => label.split(' · ').first;
  String get nativeName => label.split(' · ').last;
  bool get coreFont => font == 'NotoSansDevanagari' || font == 'NotoSansTamil';

  // These labels are prepared drafts too; independent human review is pending.
  String get draft => switch (this) {
    ParentLanguage.hindi => 'असमीक्षित मसौदा · Unchecked draft',
    ParentLanguage.tamil => 'சரிபார்க்காத வரைவு · Unchecked draft',
    ParentLanguage.telugu => 'సమీక్షించని ముసాయిదా · Unchecked draft',
    ParentLanguage.malayalam => 'പരിശോധിക്കാത്ത കരട് · Unchecked draft',
    ParentLanguage.kannada => 'ಪರಿಶೀಲಿಸದ ಕರಡು · Unchecked draft',
    ParentLanguage.bengali => 'অযাচাইকৃত খসড়া · Unchecked draft',
    ParentLanguage.marathi => 'न तपासलेला मसुदा · Unchecked draft',
    ParentLanguage.gujarati => 'ચકાસ્યા વગરનો મુસદ્દો · Unchecked draft',
    ParentLanguage.punjabi => 'ਅਣਜਾਂਚਿਆ ਖਰੜਾ · Unchecked draft',
    ParentLanguage.odia => 'ଯାଞ୍ଚ ହୋଇନଥିବା ଖସଡ଼ା · Unchecked draft',
  };
}

const indicFallback = ['NotoSansDevanagari', 'NotoSansTamil'];

class ReadingReply {
  final String sessionId, phase;
  final String? parentLang;
  final int position;
  final Map<String, dynamic>? turn, reveal;
  ReadingReply.fromJson(Map<String, dynamic> json)
    : sessionId = json['session_id'] as String,
      parentLang = json['parent_lang'] as String?,
      phase = json['phase'] as String,
      position = json['position'] as int,
      turn = json['turn'] as Map<String, dynamic>?,
      reveal = json['phase'] == 'revealed'
          ? json['reveal'] as Map<String, dynamic>?
          : null;
  String? get turnId => turn?['turn_id'] as String?;
}

/// One capability snapshot from the same guest server and the same request.
/// A failed or malformed reply is not proof that languages are unavailable.
class PreviewCapabilities {
  const PreviewCapabilities({
    required this.parents,
    required this.audioAvailable,
    required this.googleConfigured,
  });
  final Set<ParentLanguage> parents;
  final bool audioAvailable, googleConfigured;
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

  /// Returns null for an unavailable or malformed capability snapshot, while
  /// preserving the known Hindi-only contract of older fixture servers.
  Future<PreviewCapabilities?> previewCapabilities() async {
    try {
      final response = await _request(
        'GET',
        '/health',
        const Duration(seconds: 5),
      );
      if (response.statusCode != 200) return null;
      final content = jsonDecode(response.body);
      if (content is! Map || content['fixture_audio_available'] is! bool) {
        return null;
      }
      final available = content['fixture_parent_languages'];
      if (content.containsKey('fixture_parent_languages') && available is! List) {
        return null;
      }
      final parents = available == null
          ? {ParentLanguage.hindi}
          : ParentLanguage.values
                .where((p) => (available as List).contains(p.code))
                .toSet();
      return PreviewCapabilities(
        parents: Set<ParentLanguage>.unmodifiable(parents),
        audioAvailable: content['fixture_audio_available'] == true,
        googleConfigured:
            content['auth_enabled'] == true &&
            content['auth_provider'] == 'google',
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool> fixtureAudioAvailable({
    ParentLanguage parent = ParentLanguage.hindi,
  }) async {
    if (parent != ParentLanguage.hindi)
      return false; // Prepared local clips are Hindi only.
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

  Future<Set<ParentLanguage>> fixtureLanguages() async {
    try {
      final response = await _request(
        'GET',
        '/health',
        const Duration(seconds: 5),
      );
      if (response.statusCode != 200) return {ParentLanguage.hindi};
      final json = jsonDecode(response.body);
      final available = json is Map ? json['fixture_parent_languages'] : null;
      if (available is! List) return {ParentLanguage.hindi};
      return ParentLanguage.values
          .where((p) => available.contains(p.code))
          .toSet();
    } catch (_) {
      return {ParentLanguage.hindi};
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

  Future<ReadingReply> fixture({
    ParentLanguage parent = ParentLanguage.hindi,
  }) async {
    final reply = _reply(
      await _request(
        'POST',
        '/sessions',
        const Duration(seconds: 10),
        body: jsonEncode({
          'fixture_id': 'garden',
          'page_lang': 'ta-IN',
          'parent_lang': parent.code,
        }),
        lateReply: (response) => retireAbandoned(_reply(response)),
      ),
    );
    if (reply.parentLang != parent.code &&
        !(parent == ParentLanguage.hindi && reply.parentLang == null)) {
      // A mismatched response cannot be shown; use bounded retirement.
      unawaited(retireAbandoned(reply));
      throw StateError('Unexpected parent language');
    }
    return reply;
  }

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
