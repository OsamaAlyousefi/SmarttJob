import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:smart_job/theme/tokens.dart';
import 'package:smart_job/presentation/shared/widgets/smart_job_ui.dart';

class CVBuilderScreen extends StatelessWidget {
  const CVBuilderScreen({super.key});

  static const _sections = [
    ('Personal Information', 'Name, contact, location', true),
    ('Education', 'University, degree, dates', true),
    ('Experience', 'Internships, part-time work', true),
    ('Skills', 'Technical & soft skills', false),
    ('Projects', "Showcase what you've built", false),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    return Scaffold(
      body: SmartJobBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            children: [
              Text('Your CV', style: txt.headlineSmall),
              const SizedBox(height: 4),
              Text('A complete CV unlocks personalized match scores.',
                  style: txt.bodySmall),
              const SizedBox(height: 16),
              SmartJobPanel(
                child: Row(
                  children: [
                    SizedBox(
                      width: 52,
                      height: 52,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CustomPaint(
                            size: const Size(52, 52),
                            painter: _RingPainter(
                              progress: 0.67,
                              color: cs.primary,
                              trackColor: cs.outlineVariant,
                            ),
                          ),
                          Text('67%',
                              style: txt.labelLarge?.copyWith(
                                  color: cs.primary,
                                  fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('67% complete', style: txt.titleMedium),
                          Text(
                              'Add a project and your Skills section to finish.',
                              style: txt.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ..._sections.map((s) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _SectionRow(
                        title: s.$1, desc: s.$2, done: s.$3),
                  )),
              const SizedBox(height: 4),
              SmartJobPrimaryButton(label: 'Preview CV', onTap: () {}),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionRow extends StatelessWidget {
  final String title, desc;
  final bool done;
  const _SectionRow(
      {required this.title, required this.desc, required this.done});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    final tokens = Theme.of(context).extension<SmartJobTokens>()!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border.all(color: cs.outline),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: done ? tokens.diffAddBg : cs.surfaceContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              done ? LucideIcons.check : LucideIcons.plus,
              size: 18,
              color: done ? tokens.diffAddFg : cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: txt.titleMedium),
                Text(desc, style: txt.bodySmall),
              ],
            ),
          ),
          Icon(LucideIcons.chevronRight,
              size: 18, color: cs.onSurfaceVariant),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  _RingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 2;
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = trackColor;
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawCircle(center, radius, bg);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -1.5708,
      progress * 6.2832,
      false,
      fg,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.trackColor != trackColor;
}
