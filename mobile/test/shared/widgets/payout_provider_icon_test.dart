import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/shared/widgets/payout_provider_icon.dart';

void main() {
  test('e-wallets get a wallet icon, banks and the rest a bank icon', () {
    for (final p in ['GOPAY', 'OVO', 'DANA', 'SHOPEEPAY', 'LINKAJA', 'gopay']) {
      expect(payoutProviderIcon(p), Icons.account_balance_wallet_outlined, reason: p);
    }
    for (final p in ['BANK', 'BCA', 'OTHER', '']) {
      expect(payoutProviderIcon(p), Icons.account_balance, reason: p);
    }
  });
}
