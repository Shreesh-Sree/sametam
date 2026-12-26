import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'playback_contract.dart';

@JS('Audio')
extension type _Audio._(JSObject _) implements JSObject {
  external factory _Audio();
  external set src(String value);
  external JSPromise<JSAny?> play();
  external void pause();
  external void load();
  external void removeAttribute(String name);
  external void addEventListener(String type, JSFunction listener);
  external void removeEventListener(String type, JSFunction listener);
}

ReadingPlayback createPlayback() => _WebPlayback();

Future<ReadingPlayback> acquirePlayback() async => createPlayback();

/// A clip owns a browser media element, not a reusable Web Audio context.
/// Cancellation cannot wait behind a suspended context's resume promise.
class _WebPlayback implements ReadingPlayback {
  final _element = _Audio();
  final _finished = Completer<void>();
  bool _retired = false;
  late final JSFunction _ended = (() {
    if (!_finished.isCompleted) _finished.complete();
  }).toJS;
  @override
  Future<void> get completed => _finished.future;
  @override
  Future<void> start(Uint8List bytes) async {
    if (_retired) throw StateError('Retired playback');
    _element.addEventListener('ended', _ended);
    _element.src = 'data:audio/wav;base64,${base64Encode(bytes)}';
    await _element.play().toDart;
  }

  @override
  Future<void> retire() async {
    if (_retired) return;
    _retired = true;
    _element.removeEventListener('ended', _ended);
    // Each operation is terminal: clear resource and abort the pending play,
    // even if the browser promise has not yet returned.
    _element.pause();
    _element.removeAttribute('src');
    _element.load();
    if (!_finished.isCompleted) _finished.complete();
  }
}
