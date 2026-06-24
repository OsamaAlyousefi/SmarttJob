import 'package:flutter/material.dart';

/// Theme-driven outlined button. Sizing, radius, padding, border, and text
/// color all come from `outlinedButtonTheme`.
class SmartJobOutlineButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const SmartJobOutlineButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(onPressed: onTap, child: Text(label)),
    );
  }
}
