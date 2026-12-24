import 'package:flutter/material.dart';

/// A dialog with fields. All of it scrolls, so the open field stays in view
/// above the keyboard, and on a phone held sideways, where the keyboard leaves
/// a strip of about 100 px, the buttons scroll along instead of filling it.
class FormDialog extends StatelessWidget {
  const FormDialog({
    super.key,
    required this.title,
    required this.content,
    required this.actions,
  });

  final Widget title;

  /// The fields, without a scroll view of their own.
  final Widget content;
  final List<Widget> actions;

  /// Below this height, buttons that stay in place leave no room for a field.
  static const double _tightHeight = 280;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final tight = MediaQuery.sizeOf(context).height - keyboard < _tightHeight;
    // A dialog follows the keyboard with a delay of its own. The open field is
    // scrolled into view before that, and ends up hidden after all.
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: MediaQuery.removeViewInsets(
        context: context,
        removeBottom: true,
        child: AlertDialog(
          scrollable: true,
          insetPadding: tight ? const EdgeInsets.symmetric(horizontal: 40, vertical: 8) : null,
          title: title,
          // The fields keep their place in the tree when the keyboard comes up:
          // moving them would drop the focus, and with it the keyboard.
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              content,
              if (tight)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: OverflowBar(
                    alignment: MainAxisAlignment.end,
                    spacing: 8,
                    children: actions,
                  ),
                ),
            ],
          ),
          actions: tight ? null : actions,
        ),
      ),
    );
  }
}
