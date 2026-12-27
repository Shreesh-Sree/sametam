import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../silk.dart';
import 'buta.dart';
import 'tokens.dart';

/// The prepared story as a small cloth-bound book.
class StoryCover extends StatelessWidget {
  const StoryCover({super.key, this.height = 300, this.width});
  final double height;
  final double? width;
  @override
  Widget build(BuildContext context) {
    final w = width ?? height * .74;
    return ExcludeSemantics(
      child: Container(
        width: w,
        height: height,
        decoration: BoxDecoration(
          color: Tone.sheet,
          borderRadius: const BorderRadius.horizontal(
            left: Radius.circular(2),
            right: Radius.circular(5),
          ),
          boxShadow: [
            BoxShadow(
              color: Tone.ink.withValues(alpha: .16),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: w * .085,
              child: const ColoredBox(color: Tone.silk),
            ),
            const SizedBox(width: 2, child: ColoredBox(color: Tone.zari)),
            Expanded(
              child: Padding(
                padding: EdgeInsets.all(w * .06),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: Tone.silk, width: 1),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: w * .05,
                      vertical: height * .05,
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: Center(
                            child: AspectRatio(
                              aspectRatio:
                                  ButaPainter.design.width /
                                  ButaPainter.design.height,
                              child: const RepaintBoundary(
                                child: CustomPaint(painter: ButaPainter()),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: height * .035),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'மீனாவின்\nதோட்டம்',
                            textAlign: TextAlign.center,
                            textScaler: TextScaler.noScaling,
                            style: Face.book(
                              height * .078,
                              height: 1.32,
                            ).copyWith(fontFamily: 'TiroTamil'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The opening picture: silk over a page, one corner already lifted.
class LiftedSilk extends StatelessWidget {
  const LiftedSilk({super.key, required this.child});

  /// Sits on the cloth.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final low = size.height * .16;
        // Keep the hem at one gentle slope on every screen shape.
        final high = math.min(size.height * .5, low + size.width * .36);
        return Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Tone.paper),
            Positioned(
              right: size.width * .09,
              bottom: 2,
              child: Buta(height: high * 1.1),
            ),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: still ? 1 : 0, end: 1),
              duration: still ? Duration.zero : const Duration(seconds: 1),
              curve: Pace.ease,
              builder: (context, t, _) => CustomPaint(
                painter: SilkPainter(
                  backing: null,
                  leftLift: low * t,
                  rightLift: high * t,
                  maxLift: size.height,
                ),
              ),
            ),
            child,
          ],
        );
      },
    );
  }
}
