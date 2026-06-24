import 'package:flutter/material.dart';

/// Previously rendered a beige/dark gradient. After the redesign, the
/// scaffold background token (`cs.surfaceContainerLowest`) is already the
/// correct color for every theme — so this widget just passes the child
/// through. Kept for source-compat with screens that still wrap content
/// in `SmartJobBackground`.
class SmartJobBackground extends StatelessWidget {
  final Widget child;
  const SmartJobBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) => child;
}
