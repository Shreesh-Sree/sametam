import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tokens.dart';

/// The printed flower: an original block-print buta drawn in two inks. It
/// shows no person, seed, number or event, so it can't hint at an answer.
class ButaPainter extends CustomPainter {
  const ButaPainter({this.leaf = Tone.silk, this.petal = Tone.madder});
  final Color leaf, petal;

  static const Size design = Size(120, 170);

  static void draw(Canvas c, Rect box, Color leaf, Color petal, Color ground) {
    final k = math.min(box.width / design.width, box.height / design.height);
    c.save();
    c.translate(
      box.center.dx - design.width * k / 2,
      box.bottom - design.height * k,
    );
    c.scale(k);
    final green = Paint()..color = leaf, red = Paint()..color = petal;
    final cut = Paint()
      ..color = ground
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    final stem = Paint()
      ..color = leaf
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    void blade(double x, double y, double angle, double length, double width) {
      c.save();
      c.translate(x, y);
      c.rotate(angle);
      c.drawPath(
        Path()
          ..moveTo(0, 0)
          ..cubicTo(length * .2, -width, length * .7, -width * .95, length, 0)
          ..cubicTo(length * .72, width * .3, length * .3, width * .5, 0, 0)
          ..close(),
        green,
      );
      c.drawPath(
        Path()
          ..moveTo(length * .12, -width * .1)
          ..quadraticBezierTo(length * .5, -width * .38, length * .84, -1),
        cut,
      );
      for (final t in [.34, .5, .66]) {
        c.drawLine(
          Offset(length * t, -width * .28),
          Offset(length * (t + .1), -width * .58),
          cut,
        );
      }
      c.restore();
    }

    void bloom(double x, double y, double r, double tilt) {
      c.save();
      c.translate(x, y);
      c.rotate(tilt);
      Path petalPath(double w, double h) => Path()
        ..moveTo(0, 0)
        ..cubicTo(-w * .7, -h * .25, -w * .75, -h * .85, -w * .28, -h * .95)
        ..quadraticBezierTo(-w * .1, -h * .86, 0, -h)
        ..quadraticBezierTo(w * .1, -h * .86, w * .28, -h * .95)
        ..cubicTo(w * .75, -h * .85, w * .7, -h * .25, 0, 0)
        ..close();
      for (final a in [-1.32, 1.32, -.68, .68, 0.0]) {
        c.save();
        c.rotate(a);
        final p = petalPath(r * .74, r * (a == 0 ? 1.12 : 1.02));
        c.drawPath(p, red);
        c.drawPath(p, cut..strokeWidth = 1.3);
        for (final s in [-.13, 0.0, .13]) {
          c.drawLine(
            Offset(s * r * .6, -r * .42),
            Offset(s * r * 1.5, -r * .74),
            cut..strokeWidth = .9,
          );
        }
        c.restore();
      }
      // The calyx holds the petals.
      c.drawPath(
        Path()
          ..moveTo(-r * .32, -r * .1)
          ..quadraticBezierTo(-r * .2, -r * .42, 0, -r * .2)
          ..quadraticBezierTo(r * .2, -r * .42, r * .32, -r * .1)
          ..quadraticBezierTo(0, r * .34, -r * .32, -r * .1)
          ..close(),
        green,
      );
      c.restore();
    }

    void bud(double x, double y, double r, double tilt) {
      c.save();
      c.translate(x, y);
      c.rotate(tilt);
      c.drawPath(
        Path()
          ..moveTo(0, 0)
          ..cubicTo(-r, -r * .5, -r * .6, -r * 1.7, 0, -r * 2.1)
          ..cubicTo(r * .6, -r * 1.7, r, -r * .5, 0, 0)
          ..close(),
        red,
      );
      c.drawPath(
        Path()
          ..moveTo(-r * .72, -r * .75)
          ..quadraticBezierTo(-r * .2, -r * 1.25, 0, -r * .75)
          ..quadraticBezierTo(r * .2, -r * 1.25, r * .72, -r * .75)
          ..quadraticBezierTo(r * .5, r * .3, 0, r * .2)
          ..quadraticBezierTo(-r * .5, r * .3, -r * .72, -r * .75)
          ..close(),
        green,
      );
      c.restore();
    }

    c.drawPath(
      Path()
        ..moveTo(60, 168)
        ..cubicTo(52, 134, 70, 104, 60, 56),
      stem,
    );
    c.drawPath(
      Path()
        ..moveTo(61, 122)
        ..cubicTo(74, 106, 92, 104, 96, 82),
      stem..strokeWidth = 1.8,
    );
    c.drawPath(
      Path()
        ..moveTo(63, 104)
        ..cubicTo(50, 90, 30, 90, 24, 70),
      stem,
    );
    blade(58, 152, -2.62, 46, 15);
    blade(58, 146, -.5, 48, 15);
    blade(60, 128, -2.78, 34, 12);
    blade(63, 96, -.42, 28, 10);
    blade(76, 108, .1, 26, 9);
    blade(46, 91, -3.5, 25, 9);
    bud(96, 82, 7.5, .22);
    bud(24, 70, 7.5, -.3);
    bloom(60, 55, 34, -.05);
    c.restore();
  }

  @override
  void paint(Canvas canvas, Size size) =>
      draw(canvas, Offset.zero & size, leaf, petal, Tone.paper);

  @override
  bool shouldRepaint(ButaPainter old) => old.leaf != leaf || old.petal != petal;
}

class Buta extends StatelessWidget {
  const Buta({super.key, required this.height});
  final double height;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: height,
      width: height * ButaPainter.design.width / ButaPainter.design.height,
      child: const RepaintBoundary(child: CustomPaint(painter: ButaPainter())),
    ),
  );
}

/// A printed selvedge: the flower repeated along one line.
class ButaBorder extends CustomPainter {
  const ButaBorder({this.ground = Tone.paper});
  final Color ground;
  @override
  void paint(Canvas c, Size s) {
    final line = Paint()
      ..color = Tone.silk
      ..strokeWidth = 1.2;
    c.drawLine(Offset.zero, Offset(s.width, 0), line);
    c.drawLine(Offset(0, s.height), Offset(s.width, s.height), line);
    final inner = s.height - 12;
    final step = inner * .92;
    final count = math.max(1, (s.width / step).floor());
    final start = (s.width - count * step) / 2;
    for (int i = 0; i < count; i++) {
      ButaPainter.draw(
        c,
        Rect.fromLTWH(start + i * step, 6, step, inner),
        Tone.silk,
        Tone.madder,
        ground,
      );
    }
  }

  @override
  bool shouldRepaint(ButaBorder old) => old.ground != ground;
}
