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
  const SilkPainter({this.fold = 0});
  final double fold;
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
    final border = math.min(31.0, h * .34),
        y = h - border,
        tooth = math.min(13.0, border * .55);
    final band = Path()..moveTo(0, y), stitch = Path()..moveTo(0, y);
    for (int i = 0; i < 13; i++) {
      final x = w * i / 13, next = w * (i + 1) / 13;
      band
        ..lineTo((x + next) / 2, y - tooth)
        ..lineTo(next, y);
      stitch
        ..lineTo((x + next) / 2, y - tooth)
        ..lineTo(next, y);
    }
    band
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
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
      Offset(0, h - 4),
      Offset(w, h - 4),
      Paint()
        ..color = SilkColors.zari
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant SilkPainter old) => old.fold != fold;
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
      return ClipRect(
        child: SizedBox(
          key: const ValueKey('gathered-cloth'),
          height: 92 + 218 * extent,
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
      );
    },
  );
}
