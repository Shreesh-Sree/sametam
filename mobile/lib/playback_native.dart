import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

import 'playback_contract.dart';

ReadingPlayback createPlayback() => _NativePlayback();

class _NativePlayback implements ReadingPlayback {
  final _player = AudioPlayer();
  bool _retired = false;
  @override
  Future<void> get completed => _player.onPlayerComplete.first;
  @override
  Future<void> start(Uint8List bytes) async {
    // A retired pending native startup must never unmute. The release below
    // also stops and discards the dedicated player instead of reusing it.
    await _player.play(BytesSource(bytes, mimeType: 'audio/wav'), volume: 0);
    if (!_retired) await _player.setVolume(1);
  }

  @override
  Future<void> retire() async {
    if (_retired) return;
    _retired = true;
    await _player.dispose();
  }
}
