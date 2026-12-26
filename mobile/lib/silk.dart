import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'design/buta.dart';
import 'design/tokens.dart';

abstract final class SilkColors {
  static const canvas = Color(0xfff3efe4),
      paper = Color(0xfffcfaf4),
      ink = Color(0xff1f1b16),
      silk = Color(0xff005a50),
      deep = Color(0xff00433b),
      pink = Color(0xffb8104a),
      zari = Color(0xfff2c230),
      lit = Color(0xfffbe08a);
}

/// One length of silk: a green body, a woven temple border and a zari thread.
/// It covers the page until a grown-up and child lift it together.
class SilkPainter extends CustomPainter {
  const SilkPainter({
    this.fold = 0,
    this.leftLift = 0,
    this.rightLift = 0,
    this.border = 26,
    this.peek = 0,
    this.woven = false,
    this.backing = SilkColors.paper,
    this.maxLift = 48,
  });

  /// 0 hangs flat, 1 is gathered into pleats.
  final double fold;
  final double leftLift, rightLift, border, maxLift;

  /// A strip of blank page left showing under the resting hem.
  final double peek;

  /// Weaves a quiet flower into the body, tone on tone.
  final bool woven;

  /// What shows where the hem has risen. It is always blank.
  final Color? backing;

  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    if (w <= 0 || h <= 0) return;
    final f = fold.clamp(0.0, 1.0).toDouble();
    final limit = math.min(maxLift, h);
    double hem(double x) =>
        h -
        (peek + leftLift * (1 - x / w) + rightLift * x / w).clamp(0.0, limit);
    if (backing != null) {
      c.drawRect(Offset.zero & size, Paint()..color = backing!);
    }
    final body = Path()
      ..lineTo(w, 0)
      ..lineTo(w, hem(w))
      ..lineTo(0, hem(0))
      ..close();
    c.save();
    c.clipPath(body);
    c.drawRect(Offset.zero & size, Paint()..color = SilkColors.silk);
    // Soft vertical falls, the way a hanging sari catches light.
    final falls = math.max(3, (w / 130).round());
    c.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(w / falls, 0),
          [
            SilkColors.deep.withValues(alpha: .62),
            SilkColors.silk.withValues(alpha: 0),
            SilkColors.deep.withValues(alpha: .28),
            SilkColors.deep.withValues(alpha: .62),
          ],
          const [0, .42, .78, 1],
          TileMode.repeated,
        ),
    );
    final warp = Paint()
      ..color = SilkColors.deep.withValues(alpha: .22)
      ..strokeWidth = 1;
    for (double x = 1.5; x < w; x += 4) {
      c.drawLine(Offset(x, 0), Offset(x, h), warp);
    }
    if (woven && h > 420) {
      // One tone-on-tone flower woven into the body, below the question.
      final tall = math.min(h * .5, w * .95);
      c.save();
      c.translate(w - tall * .62, h * .3);
      ButaPainter.draw(
        c,
        Offset.zero & Size(tall * .72, tall),
        const Color(0xff0a665b),
        const Color(0xff0a665b),
        SilkColors.silk,
      );
      c.restore();
    }
    final edge = math.min(border, h * .4), tooth = edge * .62;
    if (f > 0) {
      const pleats = 4;
      final area = h - edge - tooth;
      for (int i = 0; i < pleats; i++) {
        final top = area * i / pleats, bottom = area * (i + 1) / pleats;
        c.drawRect(
          Rect.fromLTRB(0, top, w, bottom),
          Paint()
            ..shader = ui.Gradient.linear(
              Offset(0, top),
              Offset(0, bottom),
              [
                SilkColors.paper.withValues(alpha: .13 * f),
                SilkColors.deep.withValues(alpha: 0),
                SilkColors.ink.withValues(alpha: .34 * f),
              ],
              const [0, .3, 1],
            ),
        );
      }
    }
    double seam(double x) => hem(x) - edge;
    final count = math.max(6, (w / 24).round());
    final band = Path()..moveTo(0, seam(0)),
        stitch = Path()..moveTo(0, seam(0));
    for (int i = 0; i < count; i++) {
      final x = w * i / count, next = w * (i + 1) / count, mid = (x + next) / 2;
      for (final p in [band, stitch]) {
        p
          ..lineTo(mid, seam(mid) - tooth)
          ..lineTo(next, seam(next));
      }
    }
    band
      ..lineTo(w, hem(w))
      ..lineTo(0, hem(0))
      ..close();
    c.drawPath(band, Paint()..color = SilkColors.pink);
    c.drawPath(
      stitch,
      Paint()
        ..color = SilkColors.zari
        ..strokeWidth = 1.6
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
    for (final (gap, weight) in [(7.0, 3.0), (2.0, 1.2)]) {
      c.drawLine(
        Offset(0, hem(0) - gap),
        Offset(w, hem(w) - gap),
        Paint()
          ..color = SilkColors.zari
          ..strokeWidth = weight,
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(covariant SilkPainter old) =>
      old.fold != fold ||
      old.leftLift != leftLift ||
      old.rightLift != rightLift ||
      old.border != border ||
      old.peek != peek ||
      old.woven != woven ||
      old.backing != backing ||
      old.maxLift != maxLift;
}

/// The printed selvedge shown beside the verified line. It is decoration and
/// never a picture of an answer or event.
class GardenPageArt extends ButaBorder {
  const GardenPageArt() : super(ground: SilkColors.paper);
}

/// The running stitch that joins the book's line to its meaning.
class StitchPainter extends CustomPainter {
  const StitchPainter();
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = SilkColors.pink
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (double y = 1; y < s.height; y += 9) {
      c.drawLine(
        Offset(s.width / 2, y),
        Offset(s.width / 2, math.min(y + 4.5, s.height)),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant StitchPainter old) => false;
}

/// The cloth after the lift. It draws up from the whole screen into pleats
/// along the top edge. The server has already released the page by then.
class GatheredCloth extends StatelessWidget {
  const GatheredCloth({
    super.key,
    required this.reduceMotion,
    required this.position,
    this.total = 3,
    this.word,
  });
  final String? word;
  final bool reduceMotion;
  final int position, total;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ValueKey('gather-$position'),
    tween: Tween(begin: reduceMotion ? 0.0 : 1.0, end: 0.0),
    duration: reduceMotion ? Duration.zero : Pace.lift,
    curve: Pace.ease,
    builder: (context, t, child) {
      final extent = t.clamp(0.0, 1.0).toDouble();
      final rest =
          92.0 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
      final open = math.max(0.0, MediaQuery.sizeOf(context).height - rest);
      return Semantics(
        identifier: 'gathered-cloth',
        child: ClipRect(
          child: SizedBox(
            key: const ValueKey('gathered-cloth'),
            height: rest + open * extent,
            width: double.infinity,
            child: CustomPaint(
              painter: SilkPainter(fold: 1 - extent, border: 18),
              child: child,
            ),
          ),
        ),
      );
    },
    child: Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: EdgeInsets.fromLTRB(Space.margin(context), 14, 22, 0),
        child: StitchProgress(position: position, total: total, word: word),
      ),
    ),
  );
}

/// Where the family is in the story: three stitches, filled as they go.
class StitchProgress extends StatelessWidget {
  const StitchProgress({
    super.key,
    required this.position,
    required this.total,
    this.onPaper = false,
    this.word,
  });

  /// "Question" in the parent's language, for a screen reader.
  final String? word;
  final int position, total;
  final bool onPaper;
  @override
  Widget build(BuildContext context) => Semantics(
    label:
        '${word == null ? '' : '$word $position / $total. '}Question $position of $total',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 1; i <= total; i++)
          Container(
            width: 28,
            height: 5,
            margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(
              color: i <= position
                  ? (onPaper ? SilkColors.silk : SilkColors.zari)
                  : (onPaper
                        ? SilkColors.silk.withValues(alpha: .22)
                        : SilkColors.paper.withValues(alpha: .3)),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            '$position / $total',
            style: Face.ui(
              16,
              color: onPaper ? SilkColors.ink : SilkColors.paper,
              weight: FontWeight.w600,
              height: 1.2,
            ),
          ),
        ),
      ],
    ),
  );
}
