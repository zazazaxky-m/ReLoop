import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../theme/colors.dart';
import '../../theme/dimens.dart';
import 'word_fit_text.dart';

/// One number with its label on a plain card, matching `MetricCard` on the web.
class MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final String? hint;

  /// Leave out where three cards share a row: the label needs the width.
  final IconData? icon;

  /// Lime on ink. Use it for the one number on a screen that needs action, and
  /// only while that number is not zero.
  final bool emphasis;

  const MetricCard({
    super.key,
    required this.label,
    required this.value,
    this.hint,
    this.icon,
    this.emphasis = false,
  });

  static const _labelStyle = TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.3);
  static const _padding = 14.0;
  static const _iconSize = 18.0;

  /// Width that is left for the label in a card of [cardWidth].
  double _labelWidth(double cardWidth) =>
      cardWidth - 2 * (_padding + 1) - (icon == null ? 0 : _iconSize + ReLoopSpacing.sm);

  @override
  Widget build(BuildContext context) {
    final muted = emphasis ? ReLoopColors.onInkMuted : context.reloopMuted;
    final border = !emphasis
        ? context.reloopBorder
        : context.isDarkMode
            ? ReLoopColors.lime.withValues(alpha: 0.5)
            : ReLoopColors.ink;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(_padding),
      decoration: BoxDecoration(
        color: emphasis ? ReLoopColors.ink : context.reloopSurfaceRaised,
        borderRadius: ReLoopRadius.brLg,
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: WordFitText(
                  label,
                  maxLines: 2,
                  style: _labelStyle.copyWith(color: muted),
                ),
              ),
              if (icon != null) ...[
                const SizedBox(width: ReLoopSpacing.sm),
                Icon(
                  icon,
                  size: _iconSize,
                  color: emphasis ? ReLoopColors.lime : context.reloopMutedSoft,
                ),
              ],
            ],
          ),
          const SizedBox(height: ReLoopSpacing.sm),
          // A cut amount reads as a different one, so long values shrink.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                height: 1.1,
                letterSpacing: -0.4,
                color: emphasis ? ReLoopColors.lime : context.reloopForeground,
              ),
            ),
          ),
          if (hint != null) ...[
            const SizedBox(height: ReLoopSpacing.xs),
            Text(
              hint!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, height: 1.3, color: muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// Lays metric cards out in rows of [columns], or more where they fit without
/// leaving a gap. Every card in a row is as tall as its tallest neighbour and
/// all labels have one size. A fixed-ratio grid would overflow on phones.
class MetricRows extends StatelessWidget {
  const MetricRows({
    super.key,
    required this.children,
    this.columns = 2,
    this.spacing = ReLoopSpacing.md,
    this.fillLastRow = false,
  });

  final List<Widget> children;
  final int columns;
  final double spacing;

  /// Lets the last cards take the whole row, for an amount that needs room.
  final bool fillLastRow;

  static const double _minCardWidth = 160;

  int _columnsFor(double width) {
    final most = math.min(4, (width + spacing) ~/ (_minCardWidth + spacing));
    for (var count = most; count > columns; count--) {
      if (children.length % count == 0) return count;
    }
    return columns;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = _columnsFor(constraints.maxWidth);
        final cardWidth = (constraints.maxWidth - spacing * (columns - 1)) / columns;
        var fit = 1.0;
        for (final card in children.whereType<MetricCard>()) {
          fit = math.min(
            fit,
            longestWordFit(
              context,
              [card.label],
              MetricCard._labelStyle,
              card._labelWidth(cardWidth),
            ),
          );
        }
        return WordFit(factor: fit, child: _rows(columns));
      },
    );
  }

  Widget _rows(int columns) {
    return Column(
      children: [
        for (var start = 0; start < children.length; start += columns) ...[
          if (start > 0) SizedBox(height: spacing),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = start; i < start + columns; i++)
                  if (i < children.length || !fillLastRow) ...[
                    if (i > start) SizedBox(width: spacing),
                    Expanded(
                      child: i < children.length ? children[i] : const SizedBox.shrink(),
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
