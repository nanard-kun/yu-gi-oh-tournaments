/// Ligne de classement calculée pour un participant, quel que soit le format.
class StandingEntry {
  final String participantId;
  int matchWins;
  int matchLosses;
  int matchDraws;
  int gamesWon;
  int gamesLost;
  int points;

  /// Rang final (1 = premier). Calculé après tri.
  int rank;

  /// Libellé optionnel (ex: "Éliminé en 1/4", "Vainqueur").
  String? note;

  StandingEntry({
    required this.participantId,
    this.matchWins = 0,
    this.matchLosses = 0,
    this.matchDraws = 0,
    this.gamesWon = 0,
    this.gamesLost = 0,
    this.points = 0,
    this.rank = 0,
    this.note,
  });

  int get gamesDiff => gamesWon - gamesLost;
}
