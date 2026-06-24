import 'package:flutter/material.dart';

class SmartJobFieldInput extends StatelessWidget {
  final IconData? icon;
  final String hint;
  final TextEditingController? controller;
  final bool obscureText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;
  const SmartJobFieldInput({
    super.key,
    this.icon,
    required this.hint,
    this.controller,
    this.obscureText = false,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction,
  });

  @override
  Widget build(BuildContext context) {
    // All visual concerns (fill, border, radius, padding) come from the
    // global InputDecorationTheme. No outer Container decoration.
    return TextField(
      controller: controller,
      obscureText: obscureText,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction: textInputAction,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: icon == null ? null : Icon(icon, size: 18),
      ),
    );
  }
}
