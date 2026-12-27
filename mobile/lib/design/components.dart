import 'package:flutter/material.dart';

import 'tokens.dart';

/// Splits "हिन्दी · English" so the first language leads and the second
/// follows quietly. The text itself stays exactly as given.
TextSpan twoVoices(String label, TextStyle style) {
  final cut = RegExp(r' [·/] ').firstMatch(label);
  if (cut == null) return TextSpan(text: label, style: style);
  final size = style.fontSize ?? 16;
  return TextSpan(
    style: style,
    children: [
      TextSpan(text: label.substring(0, cut.start)),
      TextSpan(
        text: label.substring(cut.start),
        style: TextStyle(fontWeight: FontWeight.w500, fontSize: size * .88),
      ),
    ],
  );
}

/// How far [text] must shrink so that its longest word fits [width]. A word
/// broken in the middle is harder to read than a slightly smaller one.
double wholeWordScale(
  String text,
  TextStyle style,
  TextScaler scaler,
  double width,
) {
  if (!width.isFinite || width <= 0) return 1;
  final size = scaler.scale(style.fontSize ?? 16);
  var widest = width;
  for (final word in text.split(RegExp(r'\s+')).toSet()) {
    if (word.length * size * 1.3 <= width) continue;
    final painter = TextPainter(
      text: TextSpan(text: word, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    if (painter.width > widest) widest = painter.width;
    painter.dispose();
  }
  return widest > width ? (width - .5) / widest : 1;
}

/// Text that only breaks between words, at any text size and in any script.
class WholeWords extends StatelessWidget {
  const WholeWords(
    this.text, {
    super.key,
    required this.style,
    this.textAlign,
    this.twoVoiced = false,
  });
  final String text;
  final TextStyle style;
  final TextAlign? textAlign;

  /// Draw "हिन्दी · English" with the first language leading.
  final bool twoVoiced;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final fitted = style.copyWith(
        fontSize:
            (style.fontSize ?? 16) *
            wholeWordScale(
              text,
              style,
              MediaQuery.textScalerOf(context),
              box.maxWidth,
            ),
      );
      return twoVoiced
          ? Text.rich(twoVoices(text, fitted), textAlign: textAlign)
          : Text(text, style: fitted, textAlign: textAlign);
    },
  );
}

enum ActionTone {
  /// The one thing to do next.
  primary,

  /// Another real choice.
  secondary,

  /// Leaving, skipping, deleting.
  quiet,
}

/// Every press in the app. At least 52 px tall, 48 px when quiet.
class SametamAction extends StatelessWidget {
  const SametamAction({
    super.key,
    this.id,
    required this.label,
    required this.onPressed,
    this.tone = ActionTone.primary,
    this.onCloth = false,
    this.icon,
    this.busy = false,
  });
  final String? id;
  final String label;
  final VoidCallback? onPressed;
  final ActionTone tone;
  final bool onCloth, busy;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final quiet = tone == ActionTone.quiet;
    final base = Face.ui(
      quiet ? 15 : 17,
      weight: tone == ActionTone.primary ? FontWeight.w700 : FontWeight.w600,
      height: 1.25,
    );
    // The button supplies the colour, so disabled text stays readable.
    final style = TextStyle(
      fontFamily: base.fontFamily,
      fontFamilyFallback: base.fontFamilyFallback,
      fontSize: base.fontSize,
      fontWeight: base.fontWeight,
      height: base.height,
      letterSpacing: 0,
    );
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (busy) ...[
          SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: onCloth ? Tone.zari : Tone.silk,
            ),
          ),
          const SizedBox(width: 10),
        ] else if (icon != null) ...[
          Icon(icon, size: 21),
          const SizedBox(width: 10),
        ],
        Flexible(
          child: WholeWords(
            label,
            style: style,
            twoVoiced: true,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Space.corner),
    );
    final padding = EdgeInsets.symmetric(
      horizontal: quiet ? 8 : 16,
      vertical: 11,
    );
    final front = onCloth ? Tone.sheet : Tone.ink;
    BorderSide? focus(Set<WidgetState> states) =>
        states.contains(WidgetState.focused)
        ? BorderSide(color: onCloth ? Tone.zari : Tone.ink, width: 3)
        : null;
    final Widget button = switch (tone) {
      ActionTone.primary => FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: onCloth ? Tone.sheet : Tone.silk,
          foregroundColor: onCloth ? Tone.deep : Tone.sheet,
          disabledBackgroundColor: onCloth
              ? Tone.deep
              : Tone.rule.withValues(alpha: .55),
          disabledForegroundColor: onCloth ? Tone.sheet : Tone.quiet,
          shape: shape,
          padding: padding,
        ).copyWith(side: WidgetStateProperty.resolveWith(focus)),
        child: child,
      ),
      ActionTone.secondary => OutlinedButton(
        onPressed: onPressed,
        style:
            OutlinedButton.styleFrom(
              foregroundColor: front,
              disabledForegroundColor: onCloth ? Tone.sheet : Tone.quiet,
              shape: shape,
              padding: padding,
            ).copyWith(
              side: WidgetStateProperty.resolveWith(
                (states) =>
                    focus(states) ??
                    BorderSide(
                      color: onCloth
                          ? Tone.sheet.withValues(alpha: .7)
                          : states.contains(WidgetState.disabled)
                          ? Tone.rule
                          : Tone.edge,
                      width: 1.2,
                    ),
              ),
            ),
        child: child,
      ),
      ActionTone.quiet => TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: front,
          disabledForegroundColor: onCloth ? Tone.sheet : Tone.quiet,
          shape: shape,
          padding: padding,
        ).copyWith(side: WidgetStateProperty.resolveWith(focus)),
        child: child,
      ),
    };
    return Semantics(
      identifier: id,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: quiet ? 48 : 54, minWidth: 48),
        child: button,
      ),
    );
  }
}

/// A short, plain message. Trouble is marked by an icon and words as well as
/// colour.
class Notice extends StatelessWidget {
  const Notice(
    this.text, {
    super.key,
    this.trouble = false,
    this.onCloth = false,
    this.icon,
    this.style,
  });
  final String text;
  final bool trouble, onCloth;
  final IconData? icon;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final color = onCloth
        ? (trouble ? Tone.zari : Tone.sheet)
        : (trouble ? Tone.madder : Tone.quiet);
    final huge = MediaQuery.textScalerOf(context).scale(1) >= 1.6;
    final mark = icon ?? (trouble ? Icons.error_outline_rounded : null);
    return Semantics(
      liveRegion: trouble,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // At very large text the words need the whole line.
          if (mark != null && !huge) ...[
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(mark, size: 19, color: color),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: WholeWords(
              text,
              style:
                  style?.copyWith(color: color) ??
                  Face.ui(
                    huge ? 14 : 14.5,
                    color: color,
                    weight: trouble ? FontWeight.w600 : FontWeight.w400,
                    height: huge ? 1.2 : 1.45,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A thin printed rule.
class Rule extends StatelessWidget {
  const Rule({super.key, this.space = Space.s24});
  final double space;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: space),
    child: const SizedBox(
      height: 1,
      width: double.infinity,
      child: ColoredBox(color: Tone.rule),
    ),
  );
}

/// One language in the picker, always written in its own script.
class LanguageTile extends StatelessWidget {
  const LanguageTile({
    super.key,
    this.id,
    required this.native,
    required this.name,
    required this.family,
    required this.selected,
    required this.onTap,
    this.loading = false,
    this.note,
  });
  final String? id;

  /// Said with this choice by a screen reader.
  final String? note;
  final String native, name, family;
  final bool selected, loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    identifier: id,
    button: true,
    selected: selected,
    enabled: onTap != null,
    inMutuallyExclusiveGroup: true,
    label: note == null ? '$name, $native' : '$name, $native. $note',
    excludeSemantics: true,
    onTap: onTap,
    child: Material(
      color: selected ? Tone.wash : Tone.sheet,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Space.corner),
        side: BorderSide(
          color: selected ? Tone.silk : Tone.rule,
          width: selected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          native,
                          maxLines: 1,
                          style: Face.ui(
                            22,
                            family: family,
                            weight: FontWeight.w600,
                            height: 1.35,
                          ),
                        ),
                      ),
                      Text(
                        name,
                        style: Face.ui(14, color: Tone.quiet, height: 1.25),
                      ),
                    ],
                  ),
                ),
                SizedBox.square(
                  dimension: 24,
                  child: loading
                      ? const Padding(
                          padding: EdgeInsets.all(3),
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Tone.silk,
                          ),
                        )
                      : selected
                      ? const Icon(
                          Icons.check_rounded,
                          size: 24,
                          color: Tone.silk,
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Lays tiles in equal columns and drops to one when text is very large.
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.children, this.columns = 2});
  final List<Widget> children;
  final int columns;
  @override
  Widget build(BuildContext context) {
    final count = MediaQuery.textScalerOf(context).scale(1) > 1.5 ? 1 : columns;
    return Column(
      children: [
        for (int i = 0; i < children.length; i += count) ...[
          if (i > 0) const SizedBox(height: Space.s8),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int j = i; j < i + count; j++) ...[
                  if (j > i) const SizedBox(width: Space.s8),
                  Expanded(
                    child: j < children.length
                        ? children[j]
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Two or three short choices on one line, underlined like a printed tab.
class InlineChoice<T> extends StatelessWidget {
  const InlineChoice({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    required this.idFor,
    this.onCloth = false,
  });
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  final String Function(T) idFor;
  final bool onCloth;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Space.s4,
    children: [
      for (final (option, label) in options)
        Semantics(
          key: ValueKey(idFor(option)),
          identifier: idFor(option),
          button: true,
          selected: option == value,
          inMutuallyExclusiveGroup: true,
          child: InkWell(
            onTap: () => onChanged(option),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          width: 2.5,
                          color: option != value
                              ? Colors.transparent
                              : onCloth
                              ? Tone.zari
                              : Tone.silk,
                        ),
                      ),
                    ),
                    child: Text(
                      label,
                      style: Face.ui(
                        17,
                        color: onCloth ? Tone.sheet : Tone.ink,
                        weight: option == value
                            ? FontWeight.w700
                            : FontWeight.w400,
                        height: 1.3,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
