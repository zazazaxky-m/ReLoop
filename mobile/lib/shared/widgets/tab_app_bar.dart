import 'package:flutter/material.dart';

import '../../theme/colors.dart';

/// The title bar of a bottom-nav tab (Dompet, Profil, Tugas, Area): centered
/// title, no back button, same surface as the page.
AppBar reloopTabAppBar(BuildContext context, String title) {
  return AppBar(
    title: Text(
      title,
      style: TextStyle(color: context.reloopForeground, fontWeight: FontWeight.w700, fontSize: 16),
    ),
    backgroundColor: context.reloopSurface,
    elevation: 0,
    centerTitle: true,
    automaticallyImplyLeading: false,
  );
}
