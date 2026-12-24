import 'package:flutter/material.dart';

/// How much [texts] must shrink, at most to 1, so that their longest word fits
/// [maxWidth]. Without this Flutter breaks a word that is too wide in the
/// middle ("Menungg-u").
double longestWordFit(
  BuildContext context,
  Iterable<String> texts,
  TextStyle style,
  double maxWidth,
) {
  final painter = TextPainter(
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  );
  final merged = DefaultTextStyle.of(context).style.merge(style).merge(
        MediaQuery.boldTextOf(context) ? const TextStyle(fontWeight: FontWeight.bold) : null,
      );
  final size = merged.fontSize!;
  final spacing = merged.letterSpacing;
  var factor = 1.0;
  // Android makes small letters grow more than large ones, so text shrinks less
  // than its font size does. A few rounds settle that.
  for (var round = 0; round < 5; round++) {
    final shrunk = merged.copyWith(
      fontSize: size * factor,
      letterSpacing: spacing == null ? null : spacing * factor,
    );
    var longest = 0.0;
    for (final text in texts) {
      painter
        ..text = TextSpan(text: text, style: shrunk)
        ..layout();
      if (painter.minIntrinsicWidth > longest) longest = painter.minIntrinsicWidth;
    }
    if (longest <= maxWidth) break;
    // A little extra room for rounding.
    factor *= maxWidth / longest * .98;
  }
  painter.dispose();
  return factor;
}

/// Gives every [WordFitText] below it the same [factor], so labels that are
/// shown next to each other keep one size.
class WordFit extends InheritedWidget {
  const WordFit({super.key, required this.factor, required super.child});

  final double factor;

  static double? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WordFit>()?.factor;

  @override
  bool updateShouldNotify(WordFit oldWidget) => factor != oldWidget.factor;
}

/// Text that shrinks until its longest word fits, or by the factor of the
/// [WordFit] above it. Without a [WordFit] it needs its own layout pass, so it
/// cannot be used inside an `IntrinsicHeight`.
class WordFitText extends StatelessWidget {
  const WordFitText(
    this.text, {
    super.key,
    required this.style,
    this.textAlign,
    this.maxLines,
  });

  final String text;

  /// Must set a font size.
  final TextStyle style;
  final TextAlign? textAlign;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final shared = WordFit.maybeOf(context);
    if (shared != null) return _text(context, shared);
    return LayoutBuilder(
      builder: (context, constraints) =>
          _text(context, longestWordFit(context, [text], style, constraints.maxWidth)),
    );
  }

  Widget _text(BuildContext context, double factor) {
    final spacing = DefaultTextStyle.of(context).style.merge(style).letterSpacing;
    return Text(
      text,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      style: style.copyWith(
        fontSize: style.fontSize! * factor,
        letterSpacing: spacing == null ? null : spacing * factor,
      ),
    );
  }
}
