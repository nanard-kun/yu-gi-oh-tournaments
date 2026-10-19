import 'enums.dart';

/// Un tournoi, quel que soit son format.
class Tournament {
  final String id;
  String name;
  TournamentFormat format;
  TournamentStatus status;
  Era era;
  BestOf bestOf;

  /// Format Ligue : aller/retour (chaque paire se rencontre 2 fois).
  bool doubleRoundRobin;

  /// Format Montée/Descente : nombre de parties (rounds) défini à la création.
  int? ladderTotalRounds;

  /// Format Coupe du monde : nombre de poules et de qualifiés par poule.
  int? worldCupGroupCount;
  int? worldCupQualifiersPerGroup;

  /// Round courant en cours de la phase active (suisse, ligue, ladder...).
  int currentRoundNumber;

  /// Vrai lorsque la phase suisse est terminée et qu'on est passé en top (format swiss).
  bool swissTopStarted;

  final DateTime createdAt;
  DateTime? closedAt;

  Tournament({
    required this.id,
    required this.name,
    required this.format,
    this.status = TournamentStatus.setup,
    required this.era,
    required this.bestOf,
    this.doubleRoundRobin = false,
    this.ladderTotalRounds,
    this.worldCupGroupCount,
    this.worldCupQualifiersPerGroup,
    this.currentRoundNumber = 1,
    this.swissTopStarted = false,
    DateTime? createdAt,
    this.closedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'format': format.name,
    'status': status.name,
    'era': era.name,
    'bestOf': bestOf.games,
    'doubleRoundRobin': doubleRoundRobin ? 1 : 0,
    'ladderTotalRounds': ladderTotalRounds,
    'worldCupGroupCount': worldCupGroupCount,
    'worldCupQualifiersPerGroup': worldCupQualifiersPerGroup,
    'currentRoundNumber': currentRoundNumber,
    'swissTopStarted': swissTopStarted ? 1 : 0,
    'createdAt': createdAt.toIso8601String(),
    'closedAt': closedAt?.toIso8601String(),
  };

  factory Tournament.fromMap(Map<String, dynamic> map) => Tournament(
    id: map['id'] as String,
    name: map['name'] as String,
    format: TournamentFormat.fromName(map['format'] as String),
    status: TournamentStatus.fromName(map['status'] as String),
    era: Era.fromName(map['era'] as String),
    bestOf: BestOf.fromGames(map['bestOf'] as int? ?? 3),
    doubleRoundRobin: (map['doubleRoundRobin'] as int? ?? 0) == 1,
    ladderTotalRounds: map['ladderTotalRounds'] as int?,
    worldCupGroupCount: map['worldCupGroupCount'] as int?,
    worldCupQualifiersPerGroup: map['worldCupQualifiersPerGroup'] as int?,
    currentRoundNumber: map['currentRoundNumber'] as int? ?? 1,
    swissTopStarted: (map['swissTopStarted'] as int? ?? 0) == 1,
    createdAt: DateTime.parse(map['createdAt'] as String),
    closedAt: map['closedAt'] != null
        ? DateTime.parse(map['closedAt'] as String)
        : null,
  );
}
