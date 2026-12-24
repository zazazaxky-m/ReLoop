import 'package:flutter/material.dart';

import '../../theme/colors.dart';
import '../../theme/icons.dart';

class MoreAction {
  const MoreAction(this.label, this.onSelected, {this.danger = false});

  final String label;
  final VoidCallback onSelected;
  final bool danger;
}

/// The actions of a card that are not its next step, behind one button.
class MoreActions extends StatelessWidget {
  const MoreActions({super.key, required this.actions});

  final List<MoreAction> actions;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();
    return PopupMenuButton<MoreAction>(
      tooltip: 'Aksi lain',
      icon: Icon(ReLoopIcons.more, size: 20, color: context.reloopMuted),
      onSelected: (action) => action.onSelected(),
      itemBuilder: (context) => [
        for (final action in actions)
          PopupMenuItem(
            value: action,
            child: Text(
              action.label,
              style: action.danger ? TextStyle(color: context.reloopTone('danger').text) : null,
            ),
          ),
      ],
    );
  }
}
