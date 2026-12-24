import 'package:flutter/material.dart';
import '../../theme/colors.dart';
import '../../theme/dimens.dart';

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

  @override
  Widget build(BuildContext context) {
    final muted = emphasis ? ReLoopColors.onInkMuted : context.reloopMuted;
    final border = !emphasis
        ? context.reloopBorder
        : context.isDarkMode
            ? ReLoopColors.lime.withValues(alpha: 0.5)
            : ReLoopColors.ink;
    // One word cannot wrap, so it shrinks instead of breaking.
    final oneWord = !label.contains(' ');
    final labelText = Text(
      label,
      maxLines: oneWord ? 1 : 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: muted,
      ),
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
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
                child: oneWord
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: labelText,
                      )
                    : labelText,
              ),
              if (icon != null) ...[
                const SizedBox(width: ReLoopSpacing.sm),
                Icon(
                  icon,
                  size: 18,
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

/// Lays metric cards out in rows of [columns], every card in a row as tall as
/// its tallest neighbour. A fixed-ratio grid would overflow on phones.
class MetricRows extends StatelessWidget {
  const MetricRows({
    super.key,
    required this.children,
    this.columns = 2,
    this.spacing = ReLoopSpacing.md,
  });

  final List<Widget> children;
  final int columns;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var start = 0; start < children.length; start += columns) ...[
          if (start > 0) SizedBox(height: spacing),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = start; i < start + columns; i++) ...[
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
