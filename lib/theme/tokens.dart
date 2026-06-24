import 'package:flutter/material.dart';

/// Custom design tokens that don't fit into the canonical `ColorScheme`
/// slots — score progress bar colors, severity badge foreground/background
/// pairs, and diff highlighting pairs.
///
/// Access: `Theme.of(context).extension<SmartJobTokens>()!.scoreGood`.
@immutable
class SmartJobTokens extends ThemeExtension<SmartJobTokens> {
  final Color scoreBad, scoreMid, scoreGood, scoreExcellent;
  final Color sevHighFg, sevHighBg, sevMedFg, sevMedBg, sevLowFg, sevLowBg;
  final Color diffRemoveFg, diffRemoveBg, diffAddFg, diffAddBg;

  const SmartJobTokens({
    required this.scoreBad,
    required this.scoreMid,
    required this.scoreGood,
    required this.scoreExcellent,
    required this.sevHighFg,
    required this.sevHighBg,
    required this.sevMedFg,
    required this.sevMedBg,
    required this.sevLowFg,
    required this.sevLowBg,
    required this.diffRemoveFg,
    required this.diffRemoveBg,
    required this.diffAddFg,
    required this.diffAddBg,
  });

  static const light = SmartJobTokens(
    scoreBad: Color(0xFFCB473F),
    scoreMid: Color(0xFFCA8A10),
    scoreGood: Color(0xFF0A8379),
    scoreExcellent: Color(0xFF3D8E53),
    sevHighFg: Color(0xFFCB473F),
    sevHighBg: Color(0xFFFFE7E4),
    sevMedFg: Color(0xFFB76B1C),
    sevMedBg: Color(0xFFFFEAD8),
    sevLowFg: Color(0xFF4C759F),
    sevLowBg: Color(0xFFE5F0FC),
    diffRemoveFg: Color(0xFFCB473F),
    diffRemoveBg: Color(0xFFFFECE9),
    diffAddFg: Color(0xFF09672E),
    diffAddBg: Color(0xFFD9F3DD),
  );

  static const dark = SmartJobTokens(
    scoreBad: Color(0xFFF66D62),
    scoreMid: Color(0xFFE1A035),
    scoreGood: Color(0xFF2BAEA1),
    scoreExcellent: Color(0xFF54B66E),
    sevHighFg: Color(0xFFF47C70),
    sevHighBg: Color(0xFF391A17),
    sevMedFg: Color(0xFFDF9555),
    sevMedBg: Color(0xFF38200A),
    sevLowFg: Color(0xFF7EA9D5),
    sevLowBg: Color(0xFF192532),
    diffRemoveFg: Color(0xFFF47C70),
    diffRemoveBg: Color(0xFF391A17),
    diffAddFg: Color(0xFF62BB78),
    diffAddBg: Color(0xFF102B17),
  );

  @override
  SmartJobTokens copyWith({
    Color? scoreBad,
    Color? scoreMid,
    Color? scoreGood,
    Color? scoreExcellent,
    Color? sevHighFg,
    Color? sevHighBg,
    Color? sevMedFg,
    Color? sevMedBg,
    Color? sevLowFg,
    Color? sevLowBg,
    Color? diffRemoveFg,
    Color? diffRemoveBg,
    Color? diffAddFg,
    Color? diffAddBg,
  }) =>
      SmartJobTokens(
        scoreBad: scoreBad ?? this.scoreBad,
        scoreMid: scoreMid ?? this.scoreMid,
        scoreGood: scoreGood ?? this.scoreGood,
        scoreExcellent: scoreExcellent ?? this.scoreExcellent,
        sevHighFg: sevHighFg ?? this.sevHighFg,
        sevHighBg: sevHighBg ?? this.sevHighBg,
        sevMedFg: sevMedFg ?? this.sevMedFg,
        sevMedBg: sevMedBg ?? this.sevMedBg,
        sevLowFg: sevLowFg ?? this.sevLowFg,
        sevLowBg: sevLowBg ?? this.sevLowBg,
        diffRemoveFg: diffRemoveFg ?? this.diffRemoveFg,
        diffRemoveBg: diffRemoveBg ?? this.diffRemoveBg,
        diffAddFg: diffAddFg ?? this.diffAddFg,
        diffAddBg: diffAddBg ?? this.diffAddBg,
      );

  @override
  SmartJobTokens lerp(ThemeExtension<SmartJobTokens>? other, double t) {
    if (other is! SmartJobTokens) return this;
    return SmartJobTokens(
      scoreBad: Color.lerp(scoreBad, other.scoreBad, t)!,
      scoreMid: Color.lerp(scoreMid, other.scoreMid, t)!,
      scoreGood: Color.lerp(scoreGood, other.scoreGood, t)!,
      scoreExcellent: Color.lerp(scoreExcellent, other.scoreExcellent, t)!,
      sevHighFg: Color.lerp(sevHighFg, other.sevHighFg, t)!,
      sevHighBg: Color.lerp(sevHighBg, other.sevHighBg, t)!,
      sevMedFg: Color.lerp(sevMedFg, other.sevMedFg, t)!,
      sevMedBg: Color.lerp(sevMedBg, other.sevMedBg, t)!,
      sevLowFg: Color.lerp(sevLowFg, other.sevLowFg, t)!,
      sevLowBg: Color.lerp(sevLowBg, other.sevLowBg, t)!,
      diffRemoveFg: Color.lerp(diffRemoveFg, other.diffRemoveFg, t)!,
      diffRemoveBg: Color.lerp(diffRemoveBg, other.diffRemoveBg, t)!,
      diffAddFg: Color.lerp(diffAddFg, other.diffAddFg, t)!,
      diffAddBg: Color.lerp(diffAddBg, other.diffAddBg, t)!,
    );
  }
}
