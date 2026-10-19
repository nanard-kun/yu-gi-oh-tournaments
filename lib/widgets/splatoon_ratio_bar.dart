import 'package:flutter/material.dart';

/// Barre de progression façon Splatoon : "bleu" recouvre de 0% à [ratio], "rouge"
/// recouvre le reste (de [ratio] à 100%), comme une jauge de couverture de territoire.
/// Affiche également le nombre de rencontres prises en compte.
class SplatoonRatioBar extends StatelessWidget {
  /// Ratio de victoire du côté "bleu" (camp A), entre 0.0 et 1.0.
  final double ratio;

  /// Ratio de matchs nuls (zone de jonction violette), entre 0.0 et 1.0.
  final double drawRatio;
  final int totalMatches;
  final String leftLabel;
  final String rightLabel;

  const SplatoonRatioBar({
    super.key,
    required this.ratio,
    this.drawRatio = 0,
    required this.totalMatches,
    required this.leftLabel,
    required this.rightLabel,
  });

  @override
  Widget build(BuildContext context) {
    final clampedRatio = ratio.clamp(0.0, 1.0);
    final clampedDraw = drawRatio.clamp(0.0, 1.0);
    final rightRatio = (1.0 - clampedRatio - clampedDraw).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: Text(leftLabel, overflow: TextOverflow.ellipsis)),
            Text(
              '$totalMatches rencontre(s)',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Expanded(
              child: Text(
                rightLabel,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 22,
            child: totalMatches == 0
                ? Container(color: Colors.grey.shade400)
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      final leftWidth = width * clampedRatio;
                      final drawWidth = width * clampedDraw;
                      final rightWidth = width * rightRatio;
                      return Stack(
                        children: [
                          Positioned(
                            left: 0,
                            top: 0,
                            bottom: 0,
                            width: leftWidth,
                            child: Container(color: Colors.blue.shade600),
                          ),
                          if (drawWidth > 0)
                            Positioned(
                              left: leftWidth,
                              top: 0,
                              bottom: 0,
                              width: drawWidth,
                              child: Container(color: Colors.purple.shade500),
                            ),
                          Positioned(
                            right: 0,
                            top: 0,
                            bottom: 0,
                            width: rightWidth,
                            child: Container(color: Colors.red.shade600),
                          ),
                          Center(
                            child: Text(
                              '${(clampedRatio * 100).toStringAsFixed(0)}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                shadows: [
                                  Shadow(blurRadius: 2, color: Colors.black87),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}
