@TestOn('browser')
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_reading/playback.dart';

void main() {
  test(
    'web retirement clears actual media element before late play settles',
    () async {
      final media = globalContext['HTMLMediaElement'] as JSObject;
      final prototype = media['prototype'] as JSObject;
      final originalPlay = prototype['play'];
      final pending = Completer<JSAny?>();
      JSObject? element;
      prototype['play'] = ((JSObject self) {
        element = self;
        return pending.future.toJS;
      }).toJSCaptureThis;
      try {
        final clip = await acquirePlayback();
        final starting = clip.start(Uint8List.fromList([0, 1]));
        expect(element, isNotNull);
        final node = element!;
        expect(
          node.callMethod<JSAny?>('getAttribute'.toJS, 'src'.toJS),
          isNotNull,
        );
        final done = clip.completed;
        await clip.retire();
        await done;
        expect(
          node.callMethod<JSAny?>('getAttribute'.toJS, 'src'.toJS),
          isNull,
        );
        expect((node['paused'] as JSBoolean).toDart, isTrue);
        pending.complete(null);
        await starting;
        expect(
          node.callMethod<JSAny?>('getAttribute'.toJS, 'src'.toJS),
          isNull,
        );
        expect((node['paused'] as JSBoolean).toDart, isTrue);
      } finally {
        prototype['play'] = originalPlay;
      }
    },
  );
}
