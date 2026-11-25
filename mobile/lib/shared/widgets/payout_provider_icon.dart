import 'package:flutter/material.dart';

const _eWallets = {'GOPAY', 'OVO', 'DANA', 'SHOPEEPAY', 'LINKAJA'};

/// Icon for a payout account: a wallet for e-wallets, a bank otherwise.
IconData payoutProviderIcon(String provider) => _eWallets.contains(provider.toUpperCase())
    ? Icons.account_balance_wallet_outlined
    : Icons.account_balance;
