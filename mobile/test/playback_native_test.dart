@TestOn('vm')
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_reading/playback_native.dart';

class FakeNativeClip implements NativeClipPlayer {
  final finished = Completer<void>();
  final operations = <String>[];
  final disposeActions = <Future<void> Function()>[];
  Completer<void>? playGate;
  Completer<void>? unmuteGate;
  bool retryable = true;

  @override
  Future<void> get completed => finished.future;
  @override
  bool get canRetryDisposal => retryable;
  @override
  Future<void> playMuted(Uint8List bytes) async {
    operations.add('playMuted');
    await playGate?.future;
  }

  @override
  Future<void> unmute() async {
    operations.add('unmute');
    await unmuteGate?.future;
  }

  @override
  Future<void> dispose() async {
    operations.add('dispose');
    if (disposeActions.isNotEmpty) await disposeActions.removeAt(0)();
  }
}

Future<void> tick() => Future<void>.delayed(Duration.zero);

void main() {
  final bytes = Uint8List.fromList([1, 2, 3]);

  test(
    'native slot retains exhausted cleanup across reader replacement',
    () async {
      final old = FakeNativeClip(), replacement = FakeNativeClip();
      var created = 0;
      final slot = NativePlaybackSlot(() => created++ == 0 ? old : replacement);
      final failure = StateError('native stop failed');
      old.disposeActions.addAll(
        List.generate(
          4,
          (_) =>
              () async => throw failure,
        ),
      );
      final first = await slot.acquire();
      await first.start(bytes);
      await expectLater(first.retire(), throwsA(sameAs(failure)));
      await expectLater(slot.acquire(), throwsA(sameAs(failure)));
      expect(
        created,
        1,
        reason: 'failed retirement cannot allocate more players',
      );
      final next = await slot.acquire();
      expect(created, 2);
      expect(old.operations.where((op) => op == 'dispose').length, 5);
      await next.start(bytes);
      await next.retire();
      expect(replacement.operations, ['playMuted', 'unmute', 'dispose']);
    },
  );

  test('slot drops terminal failure without unsafe disposal replay', () async {
    final old = FakeNativeClip(), replacement = FakeNativeClip();
    var created = 0;
    final slot = NativePlaybackSlot(() => created++ == 0 ? old : replacement);
    final first = await slot.acquire();
    final failure = StateError('terminal cleanup failure');
    old.disposeActions.add(() async {
      old.retryable = false;
      throw failure;
    });
    await expectLater(first.retire(), throwsA(sameAs(failure)));
    final next = await slot.acquire();
    await next.retire();
    expect(created, 2);
    expect(old.operations, ['dispose']);
    expect(replacement.operations, ['dispose']);
  });

  test(
    'concurrent acquisition cannot allocate against pending retirement',
    () async {
      final old = FakeNativeClip(), replacement = FakeNativeClip();
      var created = 0;
      final slot = NativePlaybackSlot(() => created++ == 0 ? old : replacement);
      final first = await slot.acquire();
      final gate = Completer<void>();
      old.disposeActions.add(() => gate.future);
      final retiring = first.retire();
      final acquire = slot.acquire();
      await expectLater(slot.acquire(), throwsStateError);
      expect(created, 1);
      gate.complete();
      await retiring;
      final next = await acquire;
      expect(created, 2);
      expect(old.operations, ['dispose']);
      await first.retire(); // late former owner cannot clear replacement.
      await next.retire();
      expect(replacement.operations, ['dispose']);
    },
  );

  testWidgets(
    'timed-out native slot acquisition retains the original in-flight cleanup',
    (tester) async {
      final old = FakeNativeClip(), replacement = FakeNativeClip();
      var created = 0;
      final slot = NativePlaybackSlot(() => created++ == 0 ? old : replacement);
      final first = await slot.acquire();
      final gate = Completer<void>();
      old.disposeActions.add(() => gate.future);
      final retiring = first.retire();
      final timed = expectLater(
        slot.acquire(),
        throwsA(isA<TimeoutException>()),
      );
      await tester.pump(const Duration(seconds: 5));
      await timed;
      expect(created, 1);
      expect(old.operations, ['dispose']);
      final resumed = slot.acquire();
      await tester.pump();
      expect(created, 1);
      expect(old.operations, ['dispose']);
      gate.complete();
      await retiring;
      final next = await resumed;
      expect(created, 2);
      await next.retire();
      expect(replacement.operations, ['dispose']);
    },
  );

  test('successful concurrent retirement shares exactly one cleanup', () async {
    final player = FakeNativeClip();
    final gate = Completer<void>();
    player.disposeActions.add(() => gate.future);
    final clip = NativeReadingPlayback(player);
    await clip.start(bytes);
    final first = clip.retire();
    final other = clip.retire();
    expect(identical(first, other), isTrue);
    expect(player.operations, ['playMuted', 'unmute', 'dispose']);
    gate.complete();
    await Future.wait([first, other]);
    await clip.retire();
    expect(player.operations, ['playMuted', 'unmute', 'dispose']);
    await expectLater(clip.start(bytes), throwsStateError);
    expect(player.operations, ['playMuted', 'unmute', 'dispose']);
  });

  test(
    'an early disposal failure retries once in the same shared attempt',
    () async {
      final player = FakeNativeClip();
      final bad = Completer<void>(), good = Completer<void>();
      final failure = StateError('release failed before terminal state');
      player.disposeActions.addAll([() => bad.future, () => good.future]);
      final clip = NativeReadingPlayback(player);
      final first = clip.retire(), concurrent = clip.retire();
      expect(identical(first, concurrent), isTrue);
      bad.completeError(failure);
      await tick();
      expect(player.operations, ['dispose', 'dispose']);
      expect(identical(first, clip.retire()), isTrue);
      await expectLater(clip.start(bytes), throwsStateError);
      good.complete();
      await Future.wait([first, concurrent]);
      await clip.retire();
      expect(player.operations, ['dispose', 'dispose']);
    },
  );

  test(
    'exhausted early failures are visible and a later call can retry',
    () async {
      final player = FakeNativeClip();
      final firstError = StateError('stop failed');
      final lastError = StateError('release failed again');
      player.disposeActions.addAll([
        () async => throw firstError,
        () async => throw lastError,
      ]);
      final clip = NativeReadingPlayback(player);
      final first = clip.retire();
      final concurrent = clip.retire();
      expect(identical(first, concurrent), isTrue);
      await expectLater(first, throwsA(sameAs(lastError)));
      expect(player.operations, ['dispose', 'dispose']);
      final later = clip.retire();
      expect(identical(first, later), isFalse);
      await later;
      await clip.retire();
      expect(player.operations, ['dispose', 'dispose', 'dispose']);
    },
  );

  test(
    'retry reaching terminal failure preserves that error without extra teardown',
    () async {
      final player = FakeNativeClip();
      final terminal = StateError('terminal platform disposal failed');
      player.disposeActions.addAll([
        () async => throw StateError('first stop failed'),
        () async {
          player.retryable = false;
          throw terminal;
        },
      ]);
      final clip = NativeReadingPlayback(player);
      await expectLater(clip.retire(), throwsA(sameAs(terminal)));
      await expectLater(clip.retire(), throwsA(sameAs(terminal)));
      expect(player.operations, ['dispose', 'dispose']);
    },
  );

  test(
    'terminal partial disposal keeps error without replaying unsafe teardown',
    () async {
      final player = FakeNativeClip();
      final failure = StateError(
        'platform disposal failed after streams closed',
      );
      player.disposeActions.add(() async {
        player.retryable = false;
        throw failure;
      });
      final clip = NativeReadingPlayback(player);
      await expectLater(clip.retire(), throwsA(sameAs(failure)));
      await expectLater(clip.retire(), throwsA(sameAs(failure)));
      await expectLater(clip.start(bytes), throwsStateError);
      expect(player.operations, ['dispose']);
    },
  );

  test(
    'late muted startup cannot unmute after successful retirement',
    () async {
      final player = FakeNativeClip()..playGate = Completer<void>();
      final clip = NativeReadingPlayback(player);
      final start = clip.start(bytes);
      expect(player.operations, ['playMuted']);
      await clip.retire();
      player.playGate!.complete();
      await start;
      expect(player.operations, ['playMuted', 'dispose']);
    },
  );

  test(
    'late muted startup cannot unmute even when cleanup fails then retries',
    () async {
      final player = FakeNativeClip()..playGate = Completer<void>();
      final failure = StateError('stop failed');
      player.disposeActions.addAll([
        () async => throw failure,
        () async => throw failure,
      ]);
      final clip = NativeReadingPlayback(player);
      final start = clip.start(bytes);
      await expectLater(clip.retire(), throwsA(sameAs(failure)));
      player.playGate!.complete();
      await start;
      await clip.retire();
      expect(player.operations, ['playMuted', 'dispose', 'dispose', 'dispose']);
    },
  );

  test(
    'retiring while an already-issued unmute settles does not re-use player',
    () async {
      final player = FakeNativeClip()..unmuteGate = Completer<void>();
      final clip = NativeReadingPlayback(player);
      final start = clip.start(bytes);
      await tick();
      expect(player.operations, ['playMuted', 'unmute']);
      // Cleanup is not blocked indefinitely behind a platform unmute future.
      await clip.retire();
      await expectLater(clip.start(bytes), throwsStateError);
      player.unmuteGate!.complete();
      await start;
      await clip.retire();
      expect(player.operations, ['playMuted', 'unmute', 'dispose']);
    },
  );
}

Matcher sameAs(Object value) => same(value);
