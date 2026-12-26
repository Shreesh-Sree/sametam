import 'dart:math' as math;

import 'package:flutter/material.dart';

abstract final class SilkColors {
  static const canvas = Color(0xfff1f6f4),
      paper = Color(0xfffbfdfc),
      ink = Color(0xff0b2420),
      silk = Color(0xff005f55),
      deep = Color(0xff00453d),
      pink = Color(0xffc80f50),
      zari = Color(0xffffcb2e),
      lit = Color(0xffffd65a);
}

class SilkPainter extends CustomPainter {
  const SilkPainter({this.fold = 0, this.leftLift = 0, this.rightLift = 0});
  final double fold, leftLift, rightLift;
  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    final f = fold.clamp(0.0, 1.0).toDouble();
    c.drawRect(Offset.zero & size, Paint()..color = SilkColors.silk);
    final grain = Paint()..color = SilkColors.deep.withValues(alpha: .23);
    for (double x = 1; x < w; x += 5) {
      c.drawRect(Rect.fromLTWH(x, 0, 1, h), grain);
    }
    if (f > 0) {
      final shadow = Paint()..color = SilkColors.deep.withValues(alpha: .3 * f);
      for (int i = 0; i < 8; i++) {
        final x = w * i / 8;
        c.drawPath(
          Path()
            ..moveTo(x, 0)
            ..lineTo(x + w / 16, h)
            ..lineTo(x + w / 8, h)
            ..close(),
          shadow,
        );
      }
    }
    final border = math.min(31.0, h * .34);
    final tooth = math.min(13.0, border * .55);
    // The lifted hem moves over an opaque silk backing, never the answer.
    double rise(double x) => (leftLift * (1 - x / w) + rightLift * x / w)
        .clamp(0.0, math.min(48.0, h / 7))
        .toDouble();
    double hem(double x) => h - rise(x);
    double seam(double x) => hem(x) - border;
    final band = Path()..moveTo(0, seam(0));
    final stitch = Path()..moveTo(0, seam(0));
    for (int i = 0; i < 13; i++) {
      final x = w * i / 13, next = w * (i + 1) / 13, mid = (x + next) / 2;
      band
        ..lineTo(mid, seam(mid) - tooth)
        ..lineTo(next, seam(next));
      stitch
        ..lineTo(mid, seam(mid) - tooth)
        ..lineTo(next, seam(next));
    }
    band
      ..lineTo(w, hem(w))
      ..lineTo(0, hem(0))
      ..close();
    final backing = Path()
      ..moveTo(0, hem(0))
      ..lineTo(w, hem(w))
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    c.drawPath(backing, Paint()..color = SilkColors.deep);
    c.drawPath(band, Paint()..color = SilkColors.pink);
    c.drawPath(
      stitch,
      Paint()
        ..color = SilkColors.zari
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
    c.drawLine(
      Offset(0, hem(0) - 4),
      Offset(w, hem(w) - 4),
      Paint()
        ..color = SilkColors.zari
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant SilkPainter old) =>
      old.fold != fold ||
      old.leftLift != leftLift ||
      old.rightLift != rightLift;
}

/// Decorative botanical paper motif, not a picture of any answer or event.
/// It is presented only beside the server-verified evidence line.
class GardenPageArt extends CustomPainter {
  const GardenPageArt();
  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    c.drawRect(Offset.zero & size, Paint()..color = SilkColors.paper);
    final pale = Paint()..color = SilkColors.silk.withValues(alpha: .12);
    final leaf = Path()
      ..moveTo(0, h * .83)
      ..cubicTo(w * .14, h * .18, w * .48, h * .04, w * .72, 0)
      ..cubicTo(w * .61, h * .63, w * .35, h * .95, 0, h)
      ..close();
    c.drawPath(leaf, pale);
    final canopy = Path()
      ..moveTo(w, h * .15)
      ..cubicTo(w * .80, h * .07, w * .63, h * .34, w * .53, h)
      ..lineTo(w, h)
      ..close();
    c.drawPath(canopy, Paint()..color = SilkColors.deep.withValues(alpha: .16));
    final ink = Paint()
      ..color = SilkColors.silk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7;
    c.drawPath(
      Path()
        ..moveTo(0, h * .93)
        ..cubicTo(w * .25, h * .65, w * .40, h * .38, w * .72, 0),
      ink,
    );
    c.drawPath(
      Path()
        ..moveTo(w * .53, h)
        ..cubicTo(w * .65, h * .48, w * .8, h * .29, w, h * .15),
      ink,
    );
    c.drawLine(
      Offset(0, h - 2),
      Offset(w, h - 2),
      Paint()
        ..color = SilkColors.zari
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant GardenPageArt oldDelegate) => false;
}

class StitchPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = SilkColors.deep
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (double y = 0; y < s.height; y += 8) {
      c.drawLine(
        Offset(s.width / 2, y),
        Offset(s.width / 2, math.min(y + 3, s.height)),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant StitchPainter old) => false;
}

class GatheredCloth extends StatelessWidget {
  const GatheredCloth({
    super.key,
    required this.reduceMotion,
    required this.position,
  });
  final bool reduceMotion;
  final int position;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ValueKey('gather-$position'),
    tween: Tween(begin: reduceMotion ? 0.0 : 1.0, end: 0.0),
    duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 650),
    curve: Curves.easeOutBack,
    builder: (context, t, child) {
      final extent = t.clamp(0.0, 1.0).toDouble();
      return Semantics(
        identifier: 'gathered-cloth',
        child: ClipRect(
          child: SizedBox(
            key: const ValueKey('gathered-cloth'),
            height:
                (92.0 *
                    MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0)) +
                218 * extent,
            width: double.infinity,
            child: CustomPaint(
              painter: SilkPainter(fold: 1 - extent),
              child: Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 12, 22, 0),
                  child: Text(
                    'समेतम · $position / 3',
                    style: const TextStyle(
                      color: SilkColors.paper,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
