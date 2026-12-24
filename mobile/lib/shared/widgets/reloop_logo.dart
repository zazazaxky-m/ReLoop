import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class ReLoopLogo extends StatelessWidget {
  final double height;
  final bool compact;

  const ReLoopLogo({super.key, this.height = 40, this.compact = false});

  @override
  Widget build(BuildContext context) {
    // The dark green "Re" disappears on a dark background, so the wordmark has
    // a copy with light letters, as on the web.
    final asset = compact
        ? 'assets/images/reloop-logo.svg'
        : Theme.of(context).brightness == Brightness.dark
            ? 'assets/images/reloop-logo-name-dark.svg'
            : 'assets/images/reloop-logo-name.svg';
    return SvgPicture.asset(
      asset,
      height: height,
    );
  }
}
