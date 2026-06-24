import 'package:flutter/material.dart';

/// Theme-driven primary button (filled, accent). Sizing, radius, padding,
/// and colors all come from `elevatedButtonTheme`.
class SmartJobPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const SmartJobPrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(onPressed: onTap, child: Text(label)),
    );
  }
}
