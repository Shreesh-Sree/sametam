import 'package:flutter/material.dart';

import '../silk.dart';

/// Sametam's look in one place. Screens use these names, never raw values.
///
/// Paper and ink carry every screen. Silk green is the one accent on paper.
/// Madder and zari belong to the cloth, its thread and the printed flower.
abstract final class Tone {
  static const paper = Color(0xfff3efe4),
      sheet = Color(0xfffcfaf4),
      ink = Color(0xff1f1b16),
      quiet = Color(0xff5c5447),
      rule = Color(0xffd5ccb9),
      edge = Color(0xff8a7f6b),
      silk = SilkColors.silk,
      deep = SilkColors.deep,
      wash = Color(0xffe1ebe2),
      madder = SilkColors.pink,
      zari = SilkColors.zari,
      lit = SilkColors.lit;
}

abstract final class Space {
  static const s4 = 4.0,
      s8 = 8.0,
      s12 = 12.0,
      s16 = 16.0,
      s24 = 24.0,
      s32 = 32.0,
      s48 = 48.0;

  /// The one corner radius for things that can be pressed or typed in.
  static const corner = 6.0;

  /// Tablets get two columns. A phone on its side is wide but far too short
  /// for them, so it keeps the phone layout.
  static bool isWide(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width >= 720 && size.height >= 560;
  }

  static double margin(BuildContext context) => isWide(context)
      ? 40
      : MediaQuery.sizeOf(context).width < 350
      ? 20
      : 24;
}

abstract final class Pace {
  static const quick = Duration(milliseconds: 160),
      settle = Duration(milliseconds: 420),
      lift = Duration(milliseconds: 760);
  static const ease = Cubic(.2, .75, .2, 1);

  static Duration of(BuildContext context, Duration normal) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : normal;
}

/// Two voices. The book speaks in Tiro, a text face drawn for Indian
/// literature. Everything a person says or presses is set in Anek, one family
/// that covers all ten reading languages.
abstract final class Face {
  /// Every script the controls may use. A script that has not been loaded is
  /// skipped, and a parent's own is loaded before their story starts.
  static const uiFallback = [
    'AnekDevanagari',
    'AnekTamil',
    'AnekTelugu',
    'AnekMalayalam',
    'AnekKannada',
    'AnekBangla',
    'AnekGujarati',
    'AnekGurmukhi',
    'AnekOdia',
  ];
  static const bookFallback = [
    'TiroTamil',
    'AnekLatin',
    'AnekDevanagari',
    'AnekTamil',
  ];

  /// Line height for large wording. Bengali, Telugu, Kannada and Odia hang
  /// parts of a letter far below the line, and those must not touch the next.
  static double leading(String family) => switch (family) {
    'AnekBangla' || 'AnekTelugu' || 'AnekKannada' || 'AnekOdia' => 1.48,
    _ => 1.34,
  };

  static TextStyle book(
    double size, {
    Color color = Tone.ink,
    double? height,
  }) => TextStyle(
    fontFamily: 'TiroDevanagariHindi',
    fontFamilyFallback: bookFallback,
    fontSize: size,
    height: height ?? (size >= 30 ? 1.2 : 1.35),
    color: color,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
  );

  static TextStyle ui(
    double size, {
    Color color = Tone.ink,
    FontWeight weight = FontWeight.w400,
    double height = 1.45,
    String? family,
  }) => TextStyle(
    fontFamily: family ?? 'AnekLatin',
    fontFamilyFallback: uiFallback,
    fontSize: size,
    height: height,
    color: color,
    fontWeight: weight,
    letterSpacing: 0,
  );
}

ThemeData sametamTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: Tone.silk).copyWith(
    primary: Tone.silk,
    onPrimary: Tone.sheet,
    surface: Tone.paper,
    onSurface: Tone.ink,
    outline: Tone.edge,
    error: Tone.madder,
  );
  return ThemeData(
    useMaterial3: true,
    visualDensity: VisualDensity.standard,
    scaffoldBackgroundColor: Tone.paper,
    colorScheme: scheme,
    fontFamily: 'AnekLatin',
    fontFamilyFallback: Face.uiFallback,
    focusColor: Tone.zari.withValues(alpha: .5),
    splashFactory: InkRipple.splashFactory,
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: Tone.sheet,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      labelStyle: Face.ui(17, color: Tone.quiet),
      enabledBorder: fieldEdge(Tone.edge, 1),
      disabledBorder: fieldEdge(Tone.rule, 1),
      focusedBorder: fieldEdge(Tone.silk, 2.5),
      errorBorder: fieldEdge(Tone.madder, 1.5),
      focusedErrorBorder: fieldEdge(Tone.madder, 2.5),
    ),
  );
}

OutlineInputBorder fieldEdge(Color color, double width) => OutlineInputBorder(
  borderRadius: BorderRadius.circular(Space.corner),
  borderSide: BorderSide(color: color, width: width),
);
