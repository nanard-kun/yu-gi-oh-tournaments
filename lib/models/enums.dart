/// Époque (format de jeu) associée à un deck ou à un tournoi.
enum Era {
  goat,
  edison,
  moderne,
  genesys;

  String get label {
    switch (this) {
      case Era.goat:
        return 'Goat';
      case Era.edison:
        return 'Edison';
      case Era.moderne:
        return 'Moderne';
      case Era.genesys:
        return 'Genesys';
    }
  }

  static Era fromName(String name) =>
      Era.values.firstWhere((e) => e.name == name, orElse: () => Era.moderne);
}

/// Format de tournoi supporté par l'application.
enum TournamentFormat {
  ligue,
  top,
  bracket,
  worldCup,
  swiss,
  ladder;

  String get label {
    switch (this) {
      case TournamentFormat.ligue:
        return 'Ligue (tout le monde rencontre tout le monde)';
      case TournamentFormat.top:
        return 'Top (élimination directe type coupe du monde)';
      case TournamentFormat.bracket:
        return 'Bracket (double élimination esport)';
      case TournamentFormat.worldCup:
        return 'Coupe du monde (poules + tableau final)';
      case TournamentFormat.swiss:
        return 'Classique Yu-Gi-Oh (rounds suisses + top)';
      case TournamentFormat.ladder:
        return 'Montée / Descente';
    }
  }

  static TournamentFormat fromName(String name) => TournamentFormat.values
      .firstWhere((e) => e.name == name, orElse: () => TournamentFormat.ligue);
}

/// Statut de cycle de vie d'un tournoi.
enum TournamentStatus {
  setup, // en cours de création (participants pas encore finalisés)
  active,
  paused,
  closed;

  String get label {
    switch (this) {
      case TournamentStatus.setup:
        return 'En préparation';
      case TournamentStatus.active:
        return 'En cours';
      case TournamentStatus.paused:
        return 'En pause';
      case TournamentStatus.closed:
        return 'Clôturé';
    }
  }

  static TournamentStatus fromName(String name) => TournamentStatus.values
      .firstWhere((e) => e.name == name, orElse: () => TournamentStatus.setup);
}

/// Statut de cycle de vie d'un amical.
enum FriendlyStatus {
  active,
  closed;

  String get label {
    switch (this) {
      case FriendlyStatus.active:
        return 'En cours';
      case FriendlyStatus.closed:
        return 'Clôturé';
    }
  }

  static FriendlyStatus fromName(String name) => FriendlyStatus.values
      .firstWhere((e) => e.name == name, orElse: () => FriendlyStatus.active);
}

/// Nombre de manches gagnantes pour un match (Best Of x).
enum BestOf {
  bo1(1),
  bo3(3),
  bo5(5);

  final int games;
  const BestOf(this.games);

  /// Nombre de manches à remporter pour gagner le match.
  int get gamesToWin => (games ~/ 2) + 1;

  static BestOf fromGames(int games) => BestOf.values.firstWhere(
    (b) => b.games == games,
    orElse: () => BestOf.bo3,
  );
}

/// Issue d'un match individuel.
enum MatchStatus {
  pending,
  inProgress,
  completed;

  static MatchStatus fromName(String name) => MatchStatus.values.firstWhere(
    (e) => e.name == name,
    orElse: () => MatchStatus.pending,
  );
}

/// Étape/bracket d'un match dans les formats à élimination (top/bracket/worldCup).
enum BracketSlot {
  mainBracket,
  looserBracket,
  grandFinal,
  grandFinalReset,
  thirdPlace, // petite finale
  group; // phase de poule (coupe du monde)

  static BracketSlot fromName(String name) => BracketSlot.values.firstWhere(
    (e) => e.name == name,
    orElse: () => BracketSlot.mainBracket,
  );
}
