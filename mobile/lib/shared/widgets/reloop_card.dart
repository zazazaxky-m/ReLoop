import 'package:flutter/material.dart';

import '../../theme/colors.dart';

/// A flat bordered surface, like `Card` on the web.
class ReLoopCard extends StatelessWidget {
  const ReLoopCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.reloopSurfaceRaised,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.reloopBorder),
      ),
      child: child,
    );
  }
}

class ReLoopCardHeader extends StatelessWidget {
  const ReLoopCardHeader({super.key, required this.child}); // coverage:ignore-line
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.reloopBorder)),
        color: context.reloopSurfaceSoft,
      ),
      child: child,
    );
  }
}

class ReLoopCardTitle extends StatelessWidget {
  const ReLoopCardTitle({super.key, required this.title}); // coverage:ignore-line
  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: context.reloopForeground,
      ),
    );
  }
}

class ReLoopCardFooter extends StatelessWidget {
  const ReLoopCardFooter({super.key, required this.child}); // coverage:ignore-line
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.reloopBorder)),
        color: context.reloopSurfaceSoft,
      ),
      child: child,
    );
  }
}
