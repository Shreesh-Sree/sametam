import 'dart:typed_data';

abstract interface class ReadingPlayback {
  Future<void> start(Uint8List bytes);
  Future<void> get completed;
  Future<void> retire();
}
