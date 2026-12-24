import 'package:flutter/material.dart';

import '../../theme/colors.dart';
import '../../theme/dimens.dart';
import 'word_fit_text.dart';

/// A shortcut to a screen: a flat tile with the screen's icon and its name
/// below. All tiles look alike, so the icon and name do the telling apart.
class QuickAction extends StatelessWidget {
  const QuickAction({
    super.key,
    required this.icon,
    required this.title,
    this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback? onTap;

  /// Marks the screen that is open now.
  final bool selected;

  static const _titleStyle = TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.2);

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected ? true : null,
        child: InkWell(
          onTap: onTap,
          borderRadius: ReLoopRadius.brLg,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: selected ? context.reloopBrandSoft : context.reloopSurfaceRaised,
                    borderRadius: ReLoopRadius.brLg,
                    border: Border.all(
                      color: selected ? context.reloopBrandText : context.reloopBorder,
                    ),
                  ),
                  child: Icon(icon, color: context.reloopBrandText, size: 24),
                ),
                const SizedBox(height: ReLoopSpacing.sm),
                WordFitText(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: _titleStyle.copyWith(color: context.reloopForeground),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lays [children] out in rows of [columns]. Unlike a fixed-ratio GridView,
/// each row is as tall as its content, so tiles never overflow on narrow
/// screens or with a larger system font. When a title does not fit its tile,
/// all titles shrink together.
class QuickActionGrid extends StatelessWidget {
  const QuickActionGrid({
    super.key,
    required this.children,
    this.columns = 4,
    this.spacing = 8,
    this.runSpacing = ReLoopSpacing.md,
    this.fitTitles,
  });

  final List<Widget> children;
  final int columns;
  final double spacing;
  final double runSpacing;

  /// Titles of all tiles that are shown together, when they are spread over
  /// several grids: every grid then uses the same text size.
  final List<String>? fitTitles;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var start = 0; start < children.length; start += columns) {
      final cells = <Widget>[];
      for (var i = start; i < start + columns; i++) {
        if (i > start) cells.add(SizedBox(width: spacing));
        cells.add(Expanded(child: i < children.length ? children[i] : const SizedBox.shrink()));
      }
      if (rows.isNotEmpty) rows.add(SizedBox(height: runSpacing));
      rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: cells));
    }
    final titles =
        fitTitles ?? [for (final action in children.whereType<QuickAction>()) action.title];
    return LayoutBuilder(
      builder: (context, constraints) => WordFit(
        factor: longestWordFit(
          context,
          titles,
          QuickAction._titleStyle,
          (constraints.maxWidth - spacing * (columns - 1)) / columns,
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: rows),
      ),
    );
  }
}
