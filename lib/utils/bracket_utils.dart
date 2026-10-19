/// Utilitaires génériques pour construire un arbre d'élimination directe
/// (utilisé par les formats Top, Bracket et la phase finale de Coupe du monde).
class BracketUtils {
  /// Tailles de tableau final supportées.
  static const List<int> supportedSizes = [4, 8, 16];

  /// Utilisé quand le format "Top" est choisi directement (hors transition depuis les rounds
  /// suisses) : complète jusqu'à la prochaine taille supportée (4/8/16) en ajoutant des byes
  /// si l'effectif ne correspond pas exactement.
  static int paddedSizeFor(int participantCount) {
    for (final size in supportedSizes) {
      if (participantCount <= size) return size;
    }
    int size = 32;
    while (size < participantCount) {
      size *= 2;
    }
    return size;
  }

  /// Retourne la taille de tableau final (Top) à utiliser pour [participantCount] joueurs
  /// à l'issue des rounds suisses : élimination obligatoire, donc on prend la plus grande
  /// puissance de 2 STRICTEMENT inférieure à l'effectif de départ du tournoi.
  /// Ex: 5,6,7,8 joueurs -> Top 4 / 9..16 joueurs -> Top 8 / 3,4 joueurs -> Top 2.
  static int nextTopSizeFor(int participantCount) {
    if (participantCount <= 2) return 2;
    int size = 2;
    while (size * 2 < participantCount) {
      size *= 2;
    }
    return size;
  }

  /// Pairing du round 1 (par seed 1-based) pour un tableau de taille donnée.
  /// Les paires sont retournées dans l'ordre de jeu, chaque paire alimentant
  /// dans l'ordre le round suivant par regroupement de 2 matchs adjacents.
  static List<List<int>> firstRoundSeedPairs(int size) {
    switch (size) {
      case 2:
        return [
          [1, 2],
        ];
      case 4:
        return [
          [1, 4],
          [2, 3],
        ];
      case 8:
        return [
          [1, 8],
          [3, 6],
          [2, 7],
          [4, 5],
        ];
      case 16:
        return [
          [1, 16],
          [5, 12],
          [7, 10],
          [3, 14],
          [2, 15],
          [6, 11],
          [8, 9],
          [4, 13],
        ];
      default:
        throw ArgumentError('Taille de tableau non supportée: $size');
    }
  }

  /// Nombre de rounds nécessaires pour un tableau de taille [size] (log2).
  static int roundsFor(int size) {
    int rounds = 0;
    int s = size;
    while (s > 1) {
      s ~/= 2;
      rounds++;
    }
    return rounds;
  }
}
