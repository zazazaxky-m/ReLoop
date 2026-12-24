import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import 'reloop_button.dart';

/// Ends a list that goes on. When [onMore] fails, the list stays as it is and
/// the button can be tried again.
class ShowMoreButton extends StatefulWidget {
  const ShowMoreButton({super.key, required this.onMore});

  final Future<void> Function() onMore;

  @override
  State<ShowMoreButton> createState() => _ShowMoreButtonState();
}

class _ShowMoreButtonState extends State<ShowMoreButton> {
  bool _busy = false;

  Future<void> _load() async {
    setState(() => _busy = true);
    try {
      await widget.onMore();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.getErrorMessage(error))));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ReLoopButton(
        label: 'Tampilkan lebih banyak',
        variant: ReLoopButtonVariant.ghost,
        expanded: false,
        isLoading: _busy,
        onPressed: _load,
      ),
    );
  }
}
