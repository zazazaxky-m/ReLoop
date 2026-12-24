import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../theme/colors.dart';

/// Names the maker of the map tiles. OpenStreetMap asks for this on every map,
/// in sight without a tap, so keep a card above it by [height].
class MapCredit extends StatelessWidget {
  const MapCredit({super.key});

  static const double height = 28;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomRight,
      child: Semantics(
        link: true,
        child: GestureDetector(
          onTap: () => launchUrl(
            Uri.parse('https://www.openstreetmap.org/copyright'),
            mode: LaunchMode.externalApplication,
          ),
          child: ColoredBox(
            color: context.reloopSurface.withValues(alpha: .85),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              child: Text('© OpenStreetMap', style: TextStyle(fontSize: 11, color: context.reloopMuted)),
            ),
          ),
        ),
      ),
    );
  }
}
