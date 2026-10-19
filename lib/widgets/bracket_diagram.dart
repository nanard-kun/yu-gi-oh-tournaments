import 'package:flutter/material.dart';

/// Représente une rencontre du format Top pour le rendu "traits" façon arbre
/// d'élimination (sans case ni encadré). Les noms des joueurs n'apparaissent
/// qu'au niveau des feuilles (round 0) ; les rounds suivants ne sont que des
/// jonctions de traits verticaux/horizontaux.
class TopBracketNode {
  final String? nameA;
  final String? nameB;
  final int? scoreA;
  final int? scoreB;
  final bool completed;
  final bool? aIsWinner; // true=A gagne, false=B gagne, null=non joué/nul
  final bool isBye; // rencontre automatique (un seul participant réel)

  const TopBracketNode({
    this.nameA,
    this.nameB,
    this.scoreA,
    this.scoreB,
    this.completed = false,
    this.aIsWinner,
    this.isBye = false,
  });
}

/// Arbre d'élimination directe façon "traits" (pas de case/score encadré) : les
/// joueurs sont tout en bas (round 0 = feuilles), chaque joueur a une ligne
/// verticale qui monte. Une ligne horizontale relie deux lignes verticales pour
/// représenter une rencontre. Le chemin du vainqueur est tracé en rouge/épais :
/// - avant toute rencontre jouée, seules les toutes premières lignes verticales
///   (partant des joueurs) sont rouges (fines).
/// - une fois une rencontre décidée : les deux lignes verticales entrantes
///   deviennent rouges ET épaisses (elles indiquent que la rencontre a eu lieu),
///   la moitié de la ligne horizontale côté vainqueur devient rouge/épaisse (la
///   moitié côté perdant reste normale), et la ligne verticale qui prolonge vers
///   la rencontre suivante devient rouge/épaisse (chemin du vainqueur).
/// - en cas de bye (pas d'adversaire), aucune ligne horizontale ni score
///   factice n'apparaît : la ligne verticale du joueur est simplement prolongée
///   (rouge/épaisse) jusqu'à la rencontre suivante.
class TopEliminationTree extends StatelessWidget {
  final List<List<TopBracketNode>> rounds;
  final double playerSpacing;
  final double levelHeight;

  const TopEliminationTree({
    super.key,
    required this.rounds,
    this.playerSpacing = 90,
    this.levelHeight = 74,
  });

  @override
  Widget build(BuildContext context) {
    if (rounds.isEmpty || rounds.first.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('Aucune rencontre à afficher.'),
      );
    }
    final int leafMatchCount = rounds.first.length;
    final double width = leafMatchCount * 2 * playerSpacing;
    final double height = rounds.length * levelHeight + 46;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _TopEliminationPainter(
            rounds: rounds,
            playerSpacing: playerSpacing,
            levelHeight: levelHeight,
            height: height,
            isDark: Theme.of(context).brightness == Brightness.dark,
          ),
          child: _TopEliminationLabels(
            rounds: rounds,
            playerSpacing: playerSpacing,
            levelHeight: levelHeight,
            height: height,
          ),
        ),
      ),
    );
  }
}

/// Calcule, pour chaque round, la position (le long de l'axe horizontal) de la
/// ligne verticale de sortie ("parent stem") de chaque rencontre. round 0 :
/// moyenne des 2 positions de feuilles (ou la position du seul joueur réel en
/// cas de bye). Round > 0 : moyenne des positions de sortie des 2 rencontres
/// enfants (toujours réelles, un bye ne peut survenir qu'au round 0).
List<List<double>> _computePositions(
  List<List<TopBracketNode>> rounds,
  double playerSpacing,
) {
  double leafX(int j) => (j + 0.5) * playerSpacing;
  final round0 = <double>[];
  for (int i = 0; i < rounds[0].length; i++) {
    final node = rounds[0][i];
    if (node.isBye || node.nameA == null || node.nameB == null) {
      round0.add(node.nameA != null ? leafX(2 * i) : leafX(2 * i + 1));
    } else {
      round0.add((leafX(2 * i) + leafX(2 * i + 1)) / 2);
    }
  }
  final positions = <List<double>>[round0];
  for (int r = 1; r < rounds.length; r++) {
    final prev = positions[r - 1];
    final cur = <double>[];
    for (int i = 0; i < rounds[r].length; i++) {
      cur.add((prev[2 * i] + prev[2 * i + 1]) / 2);
    }
    positions.add(cur);
  }
  return positions;
}

class _TopEliminationPainter extends CustomPainter {
  final List<List<TopBracketNode>> rounds;
  final double playerSpacing;
  final double levelHeight;
  final double height;
  final bool isDark;

  _TopEliminationPainter({
    required this.rounds,
    required this.playerSpacing,
    required this.levelHeight,
    required this.height,
    required this.isDark,
  });

  double _flipY(double y) => height - y;

  @override
  void paint(Canvas canvas, Size size) {
    final normalPaint = Paint()
      ..color = isDark ? Colors.grey.shade600 : Colors.grey.shade500
      ..strokeWidth = 2;
    final redThin = Paint()
      ..color = Colors.red.shade400
      ..strokeWidth = 2;
    final redBold = Paint()
      ..color = Colors.red.shade600
      ..strokeWidth = 4;

    final positions = _computePositions(rounds, playerSpacing);

    void drawV(double x, double yFrom, double yTo, Paint paint) {
      canvas.drawLine(Offset(x, _flipY(yFrom)), Offset(x, _flipY(yTo)), paint);
    }

    void drawH(double xFrom, double xTo, double y, Paint paint) {
      canvas.drawLine(Offset(xFrom, _flipY(y)), Offset(xTo, _flipY(y)), paint);
    }

    double leafX(int j) => (j + 0.5) * playerSpacing;

    for (int r = 0; r < rounds.length; r++) {
      final matches = rounds[r];
      final depth = (r + 1) * levelHeight;
      final childDepth = r == 0 ? 0.0 : r * levelHeight;
      final midDepth = (childDepth + depth) / 2;

      for (int i = 0; i < matches.length; i++) {
        final node = matches[i];
        final parentPos = positions[r][i];

        final isByeMatch =
            r == 0 && (node.isBye || node.nameA == null || node.nameB == null);
        if (isByeMatch) {
          // Bye : une seule ligne continue, rouge/épaisse, du bas jusqu'à la
          // profondeur de ce round, sans jonction horizontale ni score.
          if (node.nameA == null && node.nameB == null) continue;
          drawV(parentPos, childDepth, depth, redBold);
          continue;
        }

        final leftPos = r == 0 ? leafX(2 * i) : positions[r - 1][2 * i];
        final rightPos = r == 0
            ? leafX(2 * i + 1)
            : positions[r - 1][2 * i + 1];

        // Ligne verticale entrante gauche (venant du joueur/round précédent).
        final leftChildDecided = r == 0
            ? node.completed
            : rounds[r - 1][2 * i].completed;
        final rightChildDecided = r == 0
            ? node.completed
            : rounds[r - 1][2 * i + 1].completed;

        final leftStemPaint = r == 0
            ? (node.completed ? redBold : redThin)
            : (leftChildDecided ? redBold : normalPaint);
        final rightStemPaint = r == 0
            ? (node.completed ? redBold : redThin)
            : (rightChildDecided ? redBold : normalPaint);

        drawV(leftPos, childDepth, midDepth, leftStemPaint);
        drawV(rightPos, childDepth, midDepth, rightStemPaint);

        // Ligne horizontale : moitié gagnante en rouge/épais, moitié perdante normale.
        if (node.completed) {
          final aWins = node.aIsWinner == true;
          drawH(leftPos, parentPos, midDepth, aWins ? redBold : normalPaint);
          drawH(parentPos, rightPos, midDepth, aWins ? normalPaint : redBold);
        } else {
          drawH(leftPos, rightPos, midDepth, normalPaint);
        }

        // Ligne verticale de sortie (chemin du vainqueur vers la rencontre suivante).
        drawV(
          parentPos,
          midDepth,
          depth,
          node.completed ? redBold : normalPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TopEliminationPainter oldDelegate) => true;
}

class _TopEliminationLabels extends StatelessWidget {
  final List<List<TopBracketNode>> rounds;
  final double playerSpacing;
  final double levelHeight;
  final double height;

  const _TopEliminationLabels({
    required this.rounds,
    required this.playerSpacing,
    required this.levelHeight,
    required this.height,
  });

  double _flipY(double y) => height - y;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    final positions = _computePositions(rounds, playerSpacing);
    double leafX(int j) => (j + 0.5) * playerSpacing;

    // Noms des joueurs, uniquement au niveau des feuilles (round 0), tout en bas.
    for (int i = 0; i < rounds[0].length; i++) {
      final node = rounds[0][i];
      if (node.nameA != null) {
        children.add(_playerLabel(leafX(2 * i), height, node.nameA!));
      }
      if (node.nameB != null) {
        children.add(_playerLabel(leafX(2 * i + 1), height, node.nameB!));
      }
    }

    // Scores : de part et d'autre de la ligne verticale de sortie, juste
    // au-dessus de la ligne horizontale de la rencontre.
    for (int r = 0; r < rounds.length; r++) {
      final depth = (r + 1) * levelHeight;
      final childDepth = r == 0 ? 0.0 : r * levelHeight;
      final midDepth = (childDepth + depth) / 2;
      for (int i = 0; i < rounds[r].length; i++) {
        final node = rounds[r][i];
        if (!node.completed ||
            node.isBye ||
            node.scoreA == null ||
            node.scoreB == null)
          continue;
        final parentPos = positions[r][i];
        final aWins = node.aIsWinner == true;
        final y = _flipY(midDepth) - 4;
        children.add(
          Positioned(
            left: parentPos - 34,
            top: y - 16,
            child: Text(
              '${node.scoreA}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: aWins ? Colors.green.shade700 : Colors.red.shade700,
              ),
            ),
          ),
        );
        children.add(
          Positioned(
            left: parentPos + 12,
            top: y - 16,
            child: Text(
              '${node.scoreB}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: aWins ? Colors.red.shade700 : Colors.green.shade700,
              ),
            ),
          ),
        );
      }
    }

    return Stack(children: children);
  }

  Widget _playerLabel(double x, double totalHeight, String name) {
    return Positioned(
      left: x - playerSpacing / 2 + 2,
      top: totalHeight - 18,
      width: playerSpacing - 4,
      child: Text(
        name,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12),
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
      ),
    );
  }
}

/// Représente une rencontre affichée dans un diagramme d'élimination directe
/// (utilisé par les formats Top / Bracket / Poule).
class BracketNode {
  final String labelA;
  final String labelB;
  final int? scoreA;
  final int? scoreB;
  final bool completed;
  final bool? aIsWinner; // null si non complété ou nul
  final bool highlightThirdPlace;

  const BracketNode({
    required this.labelA,
    required this.labelB,
    this.scoreA,
    this.scoreB,
    this.completed = false,
    this.aIsWinner,
    this.highlightThirdPlace = false,
  });
}

/// Diagramme d'élimination directe (format Bracket, main bracket) : disposition
/// horizontale classique, les rounds avancent de gauche à droite. Uniquement des
/// lignes normales (pas de coloration "chemin du vainqueur"), car dans un format à
/// double élimination le perdant rejoint le looser bracket : la notion de "chemin
/// du vainqueur unique" n'a pas de sens visuellement ici.
class BracketDiagram extends StatelessWidget {
  final List<List<BracketNode>> rounds;
  final bool vertical;
  final double leafSpacing;
  final double roundSpacing;
  final double boxSize;

  const BracketDiagram({
    super.key,
    required this.rounds,
    this.vertical = true,
    this.leafSpacing = 92,
    this.roundSpacing = 110,
    this.boxSize = 34,
  });

  @override
  Widget build(BuildContext context) {
    if (rounds.isEmpty || rounds.first.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('Aucune rencontre à afficher.'),
      );
    }
    final int leafCount = rounds.first.length;
    final int roundCount = rounds.length;

    final double mainAxisExtent = leafCount * leafSpacing;
    final double crossAxisExtent = roundCount * roundSpacing + roundSpacing;

    final double width = vertical ? mainAxisExtent : crossAxisExtent;
    final double height = vertical ? crossAxisExtent : mainAxisExtent;

    return SingleChildScrollView(
      scrollDirection: vertical ? Axis.horizontal : Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: vertical ? Axis.vertical : Axis.horizontal,
        reverse:
            vertical, // pour que la finale (dernier round) soit visible en haut par défaut
        child: SizedBox(
          width: width,
          height: height,
          child: CustomPaint(
            painter: _BracketPainter(
              rounds: rounds,
              vertical: vertical,
              leafSpacing: leafSpacing,
              roundSpacing: roundSpacing,
              isDark: Theme.of(context).brightness == Brightness.dark,
            ),
            child: _BracketLabels(
              rounds: rounds,
              vertical: vertical,
              leafSpacing: leafSpacing,
              roundSpacing: roundSpacing,
            ),
          ),
        ),
      ),
    );
  }
}

/// Position (le long de l'axe des feuilles) du match [i] au round [r] (0-based),
/// selon la formule classique d'alignement de bracket : centre = (i + 0.5) * unit * 2^r.
double _slotPosition(int roundIndex, int matchIndex, double leafSpacing) {
  return (matchIndex + 0.5) * leafSpacing * (1 << roundIndex);
}

class _BracketPainter extends CustomPainter {
  final List<List<BracketNode>> rounds;
  final bool vertical;
  final double leafSpacing;
  final double roundSpacing;
  final bool isDark;

  _BracketPainter({
    required this.rounds,
    required this.vertical,
    required this.leafSpacing,
    required this.roundSpacing,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final defaultPaint = Paint()
      ..color = isDark ? Colors.grey.shade600 : Colors.grey.shade500
      ..strokeWidth = 2;

    // roundCoord(r) : position "profondeur" du round r (0 = feuilles). En vertical, la
    // profondeur croît vers le haut (y diminue) ; en horizontal, elle croît vers la droite.
    double roundCoord(int r) => (r + 1) * roundSpacing;

    for (int r = 1; r < rounds.length; r++) {
      final matches = rounds[r];
      for (int i = 0; i < matches.length; i++) {
        final childAPos = _slotPosition(r - 1, 2 * i, leafSpacing);
        final childBPos = _slotPosition(r - 1, 2 * i + 1, leafSpacing);
        final parentPos = _slotPosition(r, i, leafSpacing);

        final childDepth = roundCoord(r - 1);
        final parentDepth = roundCoord(r);
        final midDepth = (childDepth + parentDepth) / 2;

        // Format Bracket (double élimination) : uniquement des lignes normales, sans
        // mise en évidence colorée du chemin du vainqueur (les joueurs éliminés du
        // main bracket rejoignent le looser bracket, la coloration "vainqueur" n'a
        // donc pas de sens ici).
        _drawSegment(
          canvas,
          childAPos,
          childDepth,
          childAPos,
          midDepth,
          defaultPaint,
        );
        _drawSegment(
          canvas,
          childBPos,
          childDepth,
          childBPos,
          midDepth,
          defaultPaint,
        );
        _drawSegment(
          canvas,
          childAPos,
          midDepth,
          childBPos,
          midDepth,
          defaultPaint,
        );
        _drawSegment(
          canvas,
          parentPos,
          midDepth,
          parentPos,
          parentDepth,
          defaultPaint,
        );
      }
    }
  }

  void _drawSegment(
    Canvas canvas,
    double aAlong,
    double aDepth,
    double bAlong,
    double bDepth,
    Paint paint,
  ) {
    final p1 = vertical
        ? Offset(aAlong, _flipY(aDepth))
        : Offset(aDepth, aAlong);
    final p2 = vertical
        ? Offset(bAlong, _flipY(bDepth))
        : Offset(bDepth, bAlong);
    canvas.drawLine(p1, p2, paint);
  }

  // En vertical, la profondeur 0 (feuilles) doit être en bas : on inverse l'axe Y en
  // se basant sur la profondeur maximale utilisée (roundSpacing * nb rounds).
  double _flipY(double depth) {
    final maxDepth = (rounds.length) * roundSpacing + roundSpacing;
    return maxDepth - depth;
  }

  @override
  bool shouldRepaint(covariant _BracketPainter oldDelegate) => true;
}

/// Étiquettes (nom + score) positionnées aux mêmes coordonnées que le painter.
class _BracketLabels extends StatelessWidget {
  final List<List<BracketNode>> rounds;
  final bool vertical;
  final double leafSpacing;
  final double roundSpacing;

  const _BracketLabels({
    required this.rounds,
    required this.vertical,
    required this.leafSpacing,
    required this.roundSpacing,
  });

  double _flipY(double depth) {
    final maxDepth = (rounds.length) * roundSpacing + roundSpacing;
    return maxDepth - depth;
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> children = [];
    for (int r = 0; r < rounds.length; r++) {
      final depth = (r + 1) * roundSpacing;
      for (int i = 0; i < rounds[r].length; i++) {
        final node = rounds[r][i];
        final pos = _slotPosition(r, i, leafSpacing);
        final along = pos;
        final d = vertical ? _flipY(depth) : depth;

        final labelWidget = _NodeLabel(node: node);
        final Offset topLeft = vertical
            ? Offset(along - leafSpacing / 2 + 4, d - 30)
            : Offset(d - roundSpacing / 2 + 6, along - 24);

        children.add(
          Positioned(
            left: topLeft.dx,
            top: topLeft.dy,
            width: vertical ? leafSpacing - 8 : roundSpacing - 16,
            child: labelWidget,
          ),
        );
      }
    }
    return Stack(children: children);
  }
}

class _NodeLabel extends StatelessWidget {
  final BracketNode node;
  const _NodeLabel({required this.node});

  @override
  Widget build(BuildContext context) {
    final aColor = node.completed
        ? (node.aIsWinner == true ? Colors.green.shade700 : Colors.red.shade700)
        : null;
    final bColor = node.completed
        ? (node.aIsWinner == false
              ? Colors.green.shade700
              : Colors.red.shade700)
        : null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: node.highlightThirdPlace
            ? Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5)
            : Theme.of(context).colorScheme.surface,
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  node.labelA,
                  style: TextStyle(
                    fontSize: node.highlightThirdPlace ? 10 : 12,
                    color: aColor,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (node.scoreA != null)
                Text(
                  '${node.scoreA}',
                  style: TextStyle(
                    fontSize: node.highlightThirdPlace ? 10 : 12,
                    fontWeight: FontWeight.bold,
                    color: aColor,
                  ),
                ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  node.labelB,
                  style: TextStyle(
                    fontSize: node.highlightThirdPlace ? 10 : 12,
                    color: bColor,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (node.scoreB != null)
                Text(
                  '${node.scoreB}',
                  style: TextStyle(
                    fontSize: node.highlightThirdPlace ? 10 : 12,
                    fontWeight: FontWeight.bold,
                    color: bColor,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
