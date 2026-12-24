import 'package:flutter/material.dart';

import '../../theme/colors.dart';
import '../../theme/dimens.dart';
import '../../theme/icons.dart';

/// Letters and colour per e-wallet: the brand's colour, dark enough for white.
const _eWallets = <String, (String, Color)>{
  'GOPAY': ('GP', Color(0xFF00780B)),
  'OVO': ('OV', Color(0xFF4C2A86)),
  'DANA': ('DN', Color(0xFF0B6FBF)),
  'SHOPEEPAY': ('SP', Color(0xFFC93A16)),
  'LINKAJA': ('LA', Color(0xFFC4161C)),
};

/// Tells payout accounts apart at a glance: each e-wallet has its own letters
/// and colour; banks and anything else get a bank icon.
class PayoutProviderMark extends StatelessWidget {
  const PayoutProviderMark({super.key, required this.provider});

  final String provider;

  @override
  Widget build(BuildContext context) {
    final wallet = _eWallets[provider.toUpperCase()];
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: wallet?.$2 ?? context.reloopSurfaceSoft,
        borderRadius: ReLoopRadius.brMd,
      ),
      child: wallet == null
          ? Icon(ReLoopIcons.bank, size: 20, color: context.reloopMuted)
          // The provider's name is written next to the mark.
          : ExcludeSemantics(
              child: Text(
                wallet.$1,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
    );
  }
}
