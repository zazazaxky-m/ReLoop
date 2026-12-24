import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/dimens.dart';

/// Whether a window of [size] shows the menu at the side instead of at the
/// bottom. A phone held sideways is wide enough but far too low for it.
bool hasSideNavigation(Size size) => size.shortestSide >= 600;

/// How wide the content of a page gets, its padding included. Phones are
/// narrower than all of these.
class PageWidth {
  PageWidth._(); // coverage:ignore-line

  /// Lists and dashboards.
  static const double page = 1040;

  /// One column of text or rows, where the eye has to follow a line.
  static const double reading = 720;

  static const double form = 600;
}

/// Gives [builder] the empty space on each side that keeps content of
/// [maxWidth] in the middle. Add it to the padding of a scroll view, so the
/// page still scrolls from its edges.
class PageGutters extends StatelessWidget {
  const PageGutters({super.key, this.maxWidth = PageWidth.page, required this.builder});

  final double maxWidth;
  final Widget Function(BuildContext context, double gutter) builder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) =>
          builder(context, math.max(0, (constraints.maxWidth - maxWidth) / 2)),
    );
  }
}

/// A [ListView] whose content stays readable on a wide screen. A [CardGrid]
/// among the [children] is built row by row, so long lists stay fast.
class PageListView extends StatelessWidget {
  const PageListView({
    super.key,
    this.padding = EdgeInsets.zero,
    this.maxWidth = PageWidth.page,
    required this.children,
  });

  final EdgeInsets padding;
  final double maxWidth;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(constraints.maxWidth, maxWidth);
        final gutter = (constraints.maxWidth - width) / 2;
        return ListView(
          padding: padding + EdgeInsets.symmetric(horizontal: gutter),
          children: [
            for (final child in children)
              if (child is CardGrid) ...child.rows(width - padding.horizontal) else child,
          ],
        );
      },
    );
  }
}

/// A [SingleChildScrollView] whose content stays readable on a wide screen.
class PageScrollView extends StatelessWidget {
  const PageScrollView({
    super.key,
    this.padding = EdgeInsets.zero,
    this.maxWidth = PageWidth.reading,
    required this.child,
  });

  final EdgeInsets padding;
  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PageGutters(
      maxWidth: maxWidth,
      builder: (context, gutter) => SingleChildScrollView(
        padding: padding + EdgeInsets.symmetric(horizontal: gutter),
        child: child,
      ),
    );
  }
}

/// Cards below each other on a phone and side by side where there is room.
/// Cards bring their own space below them.
class CardGrid extends StatelessWidget {
  const CardGrid({super.key, this.equalHeights = true, required this.children});

  /// Turn off for cards that unfold, or their neighbours grow along.
  final bool equalHeights;
  final List<Widget> children;

  static const double _spacing = ReLoopSpacing.sm;

  /// About as wide as a card on a small phone.
  static const double _minCardWidth = 300;

  static int columnsFor(double width) =>
      ((width + _spacing) / (_minCardWidth + _spacing)).floor().clamp(1, 3);

  List<Widget> rows(double width) {
    final columns = columnsFor(width);
    if (columns == 1) return children;
    return [
      for (var start = 0; start < children.length; start += columns)
        _row(children.skip(start).take(columns).toList(), columns, equalHeights: equalHeights),
    ];
  }

  static Widget _row(List<Widget> cards, int columns, {bool equalHeights = true}) {
    final row = Row(
      crossAxisAlignment: equalHeights ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < columns; i++) ...[
          if (i > 0) const SizedBox(width: _spacing),
          Expanded(child: i < cards.length ? cards[i] : const SizedBox.shrink()),
        ],
      ],
    );
    return equalHeights ? IntrinsicHeight(child: row) : row;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: rows(constraints.maxWidth),
      ),
    );
  }
}

/// [CardGrid] for a [CustomScrollView].
class SliverCardGrid extends StatelessWidget {
  const SliverCardGrid({super.key, required this.itemCount, required this.itemBuilder});

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = CardGrid.columnsFor(constraints.crossAxisExtent);
        if (columns == 1) {
          return SliverList.builder(itemCount: itemCount, itemBuilder: itemBuilder);
        }
        return SliverList.builder(
          itemCount: (itemCount / columns).ceil(),
          itemBuilder: (context, row) => CardGrid._row(
            [
              for (var i = row * columns; i < math.min(itemCount, (row + 1) * columns); i++)
                itemBuilder(context, i),
            ],
            columns,
          ),
        );
      },
    );
  }
}

/// A button or search field of a page: as wide as a phone, but not as wide as a
/// tablet.
class PageControl extends StatelessWidget {
  const PageControl({super.key, this.maxWidth = 320, required this.child});

  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = CardGrid.columnsFor(constraints.maxWidth) > 1;
        return Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(width: wide ? maxWidth : constraints.maxWidth, child: child),
        );
      },
    );
  }
}
