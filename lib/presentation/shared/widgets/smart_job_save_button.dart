import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Square bookmark toggle used on job cards — 32×32, 8px radius,
/// theme-aware colors per spec.
class SmartJobSaveButton extends StatelessWidget {
  final bool saved;
  final VoidCallback onTap;
  const SmartJobSaveButton(
      {super.key, required this.saved, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: saved ? cs.primaryContainer : cs.surfaceContainer,
          border: Border.all(
            color: saved ? cs.primary : cs.outlineVariant,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          saved ? Icons.bookmark_rounded : LucideIcons.bookmark,
          size: 15,
          color: saved ? cs.primary : cs.onSurfaceVariant,
        ),
      ),
    );
  }
}
