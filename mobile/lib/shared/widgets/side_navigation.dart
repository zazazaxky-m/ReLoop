import 'package:flutter/material.dart';

import '../../theme/colors.dart';
import '../../theme/dimens.dart';
import '../../theme/icons.dart';
import 'reloop_logo.dart';
import 'word_fit_text.dart';

class SideNavigationItem {
  const SideNavigationItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// The main thing to do in the app, in solid green like in the bottom bar.
  final bool primary;
}

/// The menu of the app on a tablet: names below the icons, or next to them
/// when [extended].
class SideNavigation extends StatefulWidget {
  const SideNavigation({
    super.key,
    required this.items,
    this.extended = false,
    this.onLogout,
  });

  final List<SideNavigationItem> items;
  final bool extended;
  final VoidCallback? onLogout;

  static const double _compactWidth = 92;
  static const double _extendedWidth = 256;

  @override
  State<SideNavigation> createState() => _SideNavigationState();
}

class _SideNavigationState extends State<SideNavigation> {
  final GlobalKey _selected = GlobalKey();

  @override
  void initState() {
    super.initState();
    // A long menu starts at the top on every page; the open one may be further
    // down.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tile = _selected.currentContext;
      if (tile == null) return;
      Scrollable.ensureVisible(
        tile,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final extended = widget.extended;
    final onLogout = widget.onLogout;
    final current = widget.items.indexWhere((item) => item.selected);
    return SizedBox(
      width: MediaQuery.paddingOf(context).left +
          (extended ? SideNavigation._extendedWidth : SideNavigation._compactWidth),
      // Tiles paint their background on the nearest Material.
      child: Material(
        color: context.reloopSurface,
        child: SafeArea(
          right: false,
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(extended ? 20 : 0, 16, extended ? 20 : 0, 12),
                child: extended
                    ? const Align(alignment: Alignment.centerLeft, child: ReLoopLogo(height: 38))
                    : const ReLoopLogo(compact: true, height: 40),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(horizontal: extended ? 12 : 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (index, item) in widget.items.indexed)
                        Padding(
                          key: index == current ? _selected : null,
                          padding: const EdgeInsets.only(bottom: 4),
                          child: _Tile(
                            icon: item.icon,
                            label: item.label,
                            extended: extended,
                            selected: item.selected,
                            primary: item.primary,
                            onTap: item.onTap,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (onLogout != null)
                Padding(
                  padding: EdgeInsets.fromLTRB(extended ? 12 : 6, 8, extended ? 12 : 6, 12),
                  child: _Tile(
                    icon: ReLoopIcons.logOut,
                    label: 'Keluar',
                    extended: extended,
                    color: context.reloopTone('danger').text,
                    onTap: onLogout,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.label,
    required this.extended,
    required this.onTap,
    this.selected = false,
    this.primary = false,
    this.color,
  });

  final IconData icon;
  final String label;
  final bool extended;
  final VoidCallback onTap;
  final bool selected;
  final bool primary;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final iconColor = color ?? (selected ? context.reloopBrandText : context.reloopMuted);
    final labelStyle = TextStyle(
      fontSize: extended ? 13 : 11,
      height: 1.2,
      fontWeight: selected || color != null ? FontWeight.w700 : FontWeight.w500,
      color: color ??
          (selected
              ? context.reloopBrandText
              : extended
                  ? context.reloopForeground
                  : context.reloopMuted),
    );
    final mark = primary
        ? Container(
            width: 44,
            height: 36,
            decoration: const BoxDecoration(
              color: ReLoopColors.brand600,
              borderRadius: BorderRadius.all(Radius.circular(12)),
            ),
            child: Icon(icon, size: 22, color: Colors.white),
          )
        : Icon(icon, size: extended ? 20 : 22, color: iconColor);

    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected ? true : null,
        child: InkWell(
          onTap: onTap,
          borderRadius: ReLoopRadius.brMd,
          child: Ink(
            decoration: BoxDecoration(
              color: selected ? context.reloopBrandSoft : null,
              borderRadius: ReLoopRadius.brMd,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: ReLoopA11y.minTouchTarget),
              child: extended
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      child: Row(
                        children: [
                          mark,
                          const SizedBox(width: 14),
                          Expanded(child: Text(label, style: labelStyle)),
                        ],
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          mark,
                          const SizedBox(height: 4),
                          WordFitText(
                            label,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            style: labelStyle,
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
