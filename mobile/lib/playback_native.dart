import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

import 'playback_contract.dart';

final _nativePlaybackSlot = NativePlaybackSlot(_AudioPlayerClip.new);

Future<ReadingPlayback> acquirePlayback() => _nativePlaybackSlot.acquire();

/// There is only one process-owned native player slot. If a reader disappears
/// while cleanup remains retryable, keep the original handle here. A later
/// reader must retire it before allocating another native player.
class NativePlaybackSlot {
  NativePlaybackSlot(this._createPlayer);
  final NativeClipPlayer Function() _createPlayer;
  NativeReadingPlayback? _owned;
  bool _acquiring = false;

  Future<ReadingPlayback> acquire() async {
    if (_acquiring) throw StateError('Native audio cleanup is already pending');
    _acquiring = true;
    try {
      final old = _owned;
      if (old != null) {
        if (!old.retirementTerminal) {
          await old.retire().timeout(const Duration(seconds: 5));
        }
        if (identical(_owned, old)) _owned = null;
      }
      late final NativeReadingPlayback clip;
      clip = NativeReadingPlayback(
        _createPlayer(),
        onRetirementSettled: () {
          if (identical(_owned, clip)) _owned = null;
        },
      );
      _owned = clip;
      return clip;
    } finally {
      _acquiring = false;
    }
  }
}

/// Minimal native driver seam; the retirement coordinator is testable without
/// constructing a platform player or making a device/media request.
abstract interface class NativeClipPlayer {
  Future<void> get completed;
  Future<void> playMuted(Uint8List bytes);
  Future<void> unmute();
  Future<void> dispose();

  /// A failed disposal can only be restarted before the underlying player has
  /// entered its terminal state. A partial terminal cleanup is not retry-safe.
  bool get canRetryDisposal;
}

class _AudioPlayerClip implements NativeClipPlayer {
  final _player = AudioPlayer();

  @override
  Future<void> get completed => _player.onPlayerComplete.first;
  @override
  Future<void> playMuted(Uint8List bytes) =>
      _player.play(BytesSource(bytes, mimeType: 'audio/wav'), volume: 0);
  @override
  Future<void> unmute() => _player.setVolume(1);
  @override
  Future<void> dispose() => _player.dispose();
  @override
  bool get canRetryDisposal => _player.state != PlayerState.disposed;
}

class NativeReadingPlayback
    implements ReadingPlayback, PlaybackRetirementStatus {
  NativeReadingPlayback(this._player, {void Function()? onRetirementSettled})
    : _onRetirementSettled = onRetirementSettled;
  final NativeClipPlayer _player;
  final void Function()? _onRetirementSettled;
  bool _retired = false;
  bool _disposed = false;
  Future<void>? _cleanup;
  Object? _terminalCleanupError;
  StackTrace? _terminalCleanupStack;

  @override
  bool get retirementTerminal => _disposed || _terminalCleanupError != null;

  @override
  Future<void> get completed => _player.completed;
  @override
  Future<void> start(Uint8List bytes) async {
    if (_retired) throw StateError('Playback was retired');
    // A retired pending native startup must never issue a late unmute. This
    // clip owns a dedicated player, which is never reused after retirement.
    await _player.playMuted(bytes);
    if (!_retired) await _player.unmute();
  }

  @override
  Future<void> retire() {
    // Retirement is irreversible for playback, even if native cleanup fails.
    _retired = true;
    if (_disposed) return Future<void>.value();
    if (_cleanup case final pending?) return pending;
    if (_terminalCleanupError case final error?) {
      return Future<void>.error(error, _terminalCleanupStack);
    }

    // Publish the shared attempt before invoking the driver: simultaneous
    // disposal paths must not start independent platform cleanup operations.
    final attempt = Completer<void>();
    _cleanup = attempt.future;
    unawaited(_disposeAttempt(attempt));
    return attempt.future;
  }

  Future<void> _disposeAttempt(Completer<void> attempt) async {
    try {
      var retryRemaining = true;
      while (true) {
        try {
          await _player.dispose();
          _disposed = true;
          _onRetirementSettled?.call();
          attempt.complete();
          return;
        } catch (error, stack) {
          // audioplayers 6.8.1 first releases/stops, then marks the player
          // disposed before closing streams and releasing the platform
          // instance. Replaying full dispose beyond that mark is unsafe.
          // If the driver cannot establish retry safety, fail closed.
          var canRetry = false;
          try {
            canRetry = _player.canRetryDisposal;
          } catch (_) {}
          if (!canRetry) {
            _terminalCleanupError = error;
            _terminalCleanupStack = stack;
            _onRetirementSettled?.call();
          }
          if (!canRetry || !retryRemaining) {
            attempt.completeError(error, stack);
            return;
          }
          // At most one immediate safe retry per shared attempt. The reader
          // and native slot preserve ownership for a later retry if needed.
          retryRemaining = false;
        }
      }
    } finally {
      // Exhausted failures before the terminal mark remain explicitly
      // retryable on a later retire() call. Never claim they succeeded.
      _cleanup = null;
    }
  }
}
