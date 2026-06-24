import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Accent-tinted pill used as a small "eyebrow" label on hero blocks.
class SmartJobHeroLabel extends StatelessWidget {
  final String label;
  const SmartJobHeroLabel({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: cs.primaryContainer,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.sparkles, size: 13, color: cs.primary),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.1,
                color: cs.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
