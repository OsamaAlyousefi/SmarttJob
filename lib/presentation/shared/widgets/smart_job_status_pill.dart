import 'package:flutter/material.dart';
import 'package:smart_job/theme/tokens.dart';

class SmartJobStatusPill extends StatelessWidget {
  final String status; // pending / interview / accepted / rejected / saved
  const SmartJobStatusPill({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = Theme.of(context).extension<SmartJobTokens>()!;

    late final Color fg;
    late final Color bg;
    late final String label;
    switch (status) {
      case 'pending':
        fg = tokens.sevMedFg;
        bg = tokens.sevMedBg;
        label = 'Pending';
        break;
      case 'interview':
        fg = cs.primary;
        bg = cs.primaryContainer;
        label = 'Interview';
        break;
      case 'accepted':
        fg = tokens.scoreExcellent;
        bg = tokens.diffAddBg;
        label = 'Accepted';
        break;
      case 'rejected':
        fg = tokens.sevHighFg;
        bg = tokens.sevHighBg;
        label = 'Rejected';
        break;
      case 'saved':
      default:
        fg = tokens.sevLowFg;
        bg = tokens.sevLowBg;
        label = 'Saved';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
