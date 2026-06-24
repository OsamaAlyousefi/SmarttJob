import 'package:flutter/material.dart';

/// Accent-filled rounded square with centered initials. If [imageUrl]
/// is supplied the image is rendered on top with a graceful fallback
/// to the initials on error.
class SmartJobAvatar extends StatelessWidget {
  final String label;
  final double size;
  final String? imageUrl;
  const SmartJobAvatar({
    super.key,
    required this.label,
    this.size = 40,
    this.imageUrl,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(size * 0.25);
    final placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: cs.primary, borderRadius: radius),
      alignment: Alignment.center,
      child: Text(
        label,
        style: TextStyle(
          fontSize: size * 0.4,
          fontWeight: FontWeight.w700,
          color: cs.onPrimary,
        ),
      ),
    );

    if (imageUrl == null || imageUrl!.isEmpty) return placeholder;

    return ClipRRect(
      borderRadius: radius,
      child: Image.network(
        imageUrl!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => placeholder,
        loadingBuilder: (ctx, child, progress) {
          if (progress == null) return child;
          return placeholder;
        },
      ),
    );
  }
}
