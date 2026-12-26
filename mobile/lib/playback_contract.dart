import 'dart:typed_data';

abstract interface class ReadingPlayback {
  Future<void> start(Uint8List bytes);
  Future<void> get completed;
  Future<void> retire();
}

/// Optional status for drivers whose failed teardown may become terminal.
abstract interface class PlaybackRetirementStatus {
  bool get retirementTerminal;
}
