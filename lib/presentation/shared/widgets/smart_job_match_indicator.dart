import 'package:flutter/material.dart';
import 'package:smart_job/theme/tokens.dart';

class SmartJobMatchIndicator extends StatelessWidget {
  final double score; // 0.0–1.0
  final List<String> matchedSkills;

  const SmartJobMatchIndicator({
    super.key,
    required this.score,
    required this.matchedSkills,
  });

  factory SmartJobMatchIndicator.fromPercent({
    Key? key,
    required int percent,
    required List<String> matchedSkills,
  }) {
    return SmartJobMatchIndicator(
      key: key,
      score: (percent / 100).clamp(0.0, 1.0),
      matchedSkills: matchedSkills,
    );
  }

  int get _percent => (score.clamp(0.0, 1.0) * 100).round();

  Color _colorFor(SmartJobTokens t) => _percent >= 80
      ? t.scoreExcellent
      : _percent >= 60
          ? t.scoreGood
          : _percent >= 40
              ? t.scoreMid
              : t.scoreBad;

  String get _label => _percent >= 80
      ? 'Excellent match'
      : _percent >= 60
          ? 'Strong match'
          : _percent >= 40
              ? 'Good match'
              : 'Low match';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = Theme.of(context).extension<SmartJobTokens>()!;
    final color = _colorFor(tokens);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cs.primary.withOpacity(0.08),
        border: Border.all(color: cs.primary.withOpacity(0.22), width: 1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            height: 32,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(32, 32),
                  painter: _MatchRingPainter(
                    progress: score.clamp(0.0, 1.0),
                    color: color,
                    track: cs.surfaceContainer,
                  ),
                ),
                Text(
                  '$_percent',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$_percent% Match',
                  style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w700,
                      fontSize: 12)),
              Text(_label,
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          const Spacer(),
          if (matchedSkills.isNotEmpty)
            Flexible(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.end,
                children: matchedSkills
                    .take(3)
                    .map((s) => Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            border: Border.all(
                                color: color.withOpacity(0.35)),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            s,
                            style: TextStyle(
                              color: color,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ))
                    .toList(),
              ),
            ),
        ],
      ),
    );
  }
}

class _MatchRingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color track;
  _MatchRingPainter({
    required this.progress,
    required this.color,
    required this.track,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 1.5;
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = track;
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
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
  bool shouldRepaint(covariant _MatchRingPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.track != track;
}
