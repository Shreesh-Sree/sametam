// Finds words that something else covers, cuts off or leaves too little room
// to read. It looks at what is painted, scrolls the whole page, and asks what
// a finger would touch at each word.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The part of [r] that is on the screen and inside every scrolling area.
Rect visiblePart(RenderBox r, Size screen) {
  var seen = MatrixUtils.transformRect(
    r.getTransformTo(null),
    Offset.zero & r.size,
  ).intersect(Offset.zero & screen);
  for (RenderObject? up = r.parent; up != null; up = up.parent) {
    if (up is RenderAbstractViewport && up is RenderBox) {
      final box = up as RenderBox;
      seen = seen.intersect(
        MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        ),
      );
    }
  }
  return seen;
}

/// True when a line ends in the middle of a word.
bool splitsWord(RenderParagraph r) {
  final text = r.text.toPlainText();
  final painter = TextPainter(
    text: r.text,
    textDirection: TextDirection.ltr,
    textScaler: r.textScaler,
    maxLines: r.maxLines,
  )..layout(maxWidth: r.constraints.maxWidth);
  var split = false;
  for (int at = 0; at < text.length && !split;) {
    final end = painter.getLineBoundary(TextPosition(offset: at)).end;
    if (end >= text.length || end <= at) break;
    split = !'${text[end - 1]}${text[end]}'.contains(RegExp(r'[\s,/-]'));
    at = text[end] == '\n' ? end + 1 : end;
  }
  painter.dispose();
  return split;
}

/// Every fault on the screen now showing, at every scroll position.
Future<Set<String>> coveredWords(WidgetTester t) async {
  final screen = t.view.physicalSize / t.view.devicePixelRatio;
  final faults = <String>{};
  final whole = <RenderParagraph, bool>{};
  String name(RenderParagraph r) {
    final words = r.text.toPlainText().replaceAll('\n', ' ');
    return '"${words.substring(0, math.min(40, words.length))}"';
  }

  void look() {
    final seen = <(RenderParagraph, Rect)>[];
    for (final r in t.renderObjectList<RenderParagraph>(
      find.byType(RichText),
    )) {
      if (r.text.toPlainText().trim().isEmpty || r.size.isEmpty) continue;
      // Icons are drawn as letters of an icon font.
      if (r.text.style?.fontFamily?.contains('Icons') ?? false) continue;
      final full = MatrixUtils.transformRect(
        r.getTransformTo(null),
        Offset.zero & r.size,
      );
      final part = visiblePart(r, screen);
      var sideways = false;
      for (RenderObject? up = r.parent; up != null; up = up.parent) {
        if (up is RenderViewportBase && up.axis == Axis.horizontal)
          sideways = true;
        if (up is RenderAbstractViewport &&
            '$up'.contains('SingleChild') &&
            (up as dynamic).axis == Axis.horizontal)
          sideways = true;
      }
      if (!sideways && (full.left < -1 || full.right > screen.width + 1)) {
        faults.add('${name(r)} runs off the side');
      }
      if (r.didExceedMaxLines) faults.add('${name(r)} is cut short');
      if (splitsWord(r)) faults.add('${name(r)} breaks inside a word');
      final notch = t.view.padding;
      if (full.left < notch.left / t.view.devicePixelRatio - 1 ||
          full.right >
              screen.width - notch.right / t.view.devicePixelRatio + 1) {
        if (!sideways) faults.add('${name(r)} sits under the camera cut-out');
      }
      whole[r] =
          (whole[r] ?? false) ||
          part.height >= full.height - 1 ||
          full.height > screen.height * .25;
      if (part.width < 4 || part.height < 8) continue;
      seen.add((r, part));
      for (final y in [part.top + 3, part.center.dy, part.bottom - 3]) {
        for (final x in [part.left + 2, part.center.dx, part.right - 2]) {
          final hit = t.hitTestOnBinding(Offset(x, y));
          if (!hit.path.any((e) => e.target == r)) {
            faults.add('${name(r)} is covered at ${x.round()}, ${y.round()}');
          }
        }
      }
    }
    for (int i = 0; i < seen.length; i++) {
      for (int j = i + 1; j < seen.length; j++) {
        final shared = seen[i].$2.intersect(seen[j].$2);
        if (shared.width > 2 && shared.height > 4) {
          faults.add('${name(seen[i].$1)} overlaps ${name(seen[j].$1)}');
        }
      }
    }
  }

  final scrollers = t
      .stateList<ScrollableState>(find.byType(Scrollable))
      .where((s) => s.position.axis == Axis.vertical)
      .where(
        (s) => s.context.findAncestorWidgetOfExactType<EditableText>() == null,
      )
      .toList();
  look();
  for (final s in scrollers) {
    final position = s.position;
    final start = position.pixels, room = position.viewportDimension;
    if (position.maxScrollExtent > 0 && room < screen.height * .5) {
      faults.add(
        'only ${(100 * room / screen.height).round()}% of the height scrolls',
      );
    }
    for (
      double at = 0;
      position.maxScrollExtent > 0;
      at += math.max(40, room * .5)
    ) {
      position.jumpTo(math.min(at, position.maxScrollExtent));
      await t.pump();
      look();
      if (at >= position.maxScrollExtent) break;
    }
    position.jumpTo(start);
    await t.pump();
  }
  for (final MapEntry(key: r, value: ok) in whole.entries) {
    if (!ok && r.attached) faults.add('${name(r)} can never be read whole');
  }
  final error = t.takeException();
  if (error != null) faults.add('$error'.split('\n').first);
  return faults;
}
