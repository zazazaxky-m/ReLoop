import 'package:flutter/material.dart';
import '../../theme/colors.dart';
import 'adaptive_layout.dart';

/// One row of choices that scrolls sideways when it does not fit.
class ReLoopFilterChips extends StatelessWidget {
  final List<String> options;
  final String? selected;
  final ValueChanged<String?> onSelected;

  /// Text of the choice that clears the filter. Name the subject when two rows
  /// stand together ("Semua peran", "Semua status").
  final String allLabel;

  /// Text shown for an option; the raw option is still what [onSelected]
  /// receives. Defaults to the option itself.
  final String Function(String option)? labelOf;

  /// Lets the row run to the screen edge while its first chip lines up with
  /// the content below.
  final EdgeInsetsGeometry padding;

  /// The width of the page below, when it is not [PageWidth.page].
  final double maxWidth;

  const ReLoopFilterChips({
    super.key,
    required this.options,
    this.selected,
    required this.onSelected,
    this.allLabel = 'Semua',
    this.labelOf,
    this.padding = EdgeInsets.zero,
    this.maxWidth = PageWidth.page,
  });

  @override
  Widget build(BuildContext context) {
    return PageGutters(
      maxWidth: maxWidth,
      builder: (context, gutter) => Align(
        alignment: Alignment.centerLeft,
        heightFactor: 1,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: padding.add(EdgeInsets.symmetric(horizontal: gutter)),
          child: Row(
            children: [
              _chip(context, null, allLabel),
              for (final option in options) ...[
                const SizedBox(width: 8),
                _chip(context, option, labelOf?.call(option) ?? option),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, String? value, String label) {
    final isSelected = value == selected;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      showCheckmark: false,
      onSelected: (_) => onSelected(value),
      backgroundColor: context.reloopSurfaceRaised,
      selectedColor: context.reloopBrandSoft,
      side: BorderSide(color: isSelected ? context.reloopBrandText : context.reloopBorder),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      labelStyle: TextStyle(
        color: isSelected ? context.reloopBrandText : context.reloopForeground,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
