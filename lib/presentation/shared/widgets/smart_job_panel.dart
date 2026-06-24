import 'package:flutter/material.dart';

/// Theme-driven card used across Home, Profile, CV Enhance, Job Detail, etc.
/// Matches the design spec: 14px radius, 1px cs.outline border, flat
/// (no shadow), 16px internal padding by default.
class SmartJobPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const SmartJobPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border.all(color: cs.outline, width: 1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }
}
