import 'enums.dart';

/// Un match entre deux participants (ou un bye si participantBId est null).
class TournamentMatch {
  final String id;
  final String tournamentId;

  /// Numéro de round au sein de la phase courante (1, 2, 3...).
  int roundNumber;

  /// Étiquette lisible de la phase/round (ex: "Round Suisse 1", "Quart de finale", "Table 3 - Ronde 2").
  String stageLabel;

  /// Bracket/segment auquel appartient ce match.
  BracketSlot bracketSlot;

  /// Numéro de poule (format coupe du monde) - null si non applicable.
  int? groupNumber;

  /// Numéro de table (format montée/descente) - null si non applicable.
  int? tableNumber;

  /// Position du match dans son round, utilisée pour reconstituer l'arbre du bracket (0-based).
  int position;

  String? participantAId;
  String? participantBId; // null => bye (participantA qualifié directement)

  final BestOf bestOf;

  int gamesWonA;
  int gamesWonB;

  MatchStatus status;

  /// Id du participant vainqueur. Null si match nul ou non terminé.
  String? winnerParticipantId;
  bool isDraw;

  /// Id du match suivant dans lequel le vainqueur sera placé (bracket/top).
  String? nextMatchId;

  /// Slot ('A' ou 'B') dans le match suivant où placer le vainqueur.
  String? nextMatchSlot;

  /// Pour le bracket double élimination : id du match du looser bracket où va le perdant.
  String? looserNextMatchId;
  String? looserNextMatchSlot;

  final DateTime createdAt;
  DateTime? completedAt;

  TournamentMatch({
    required this.id,
    required this.tournamentId,
    required this.roundNumber,
    required this.stageLabel,
    required this.bracketSlot,
    this.groupNumber,
    this.tableNumber,
    this.position = 0,
    this.participantAId,
    this.participantBId,
    required this.bestOf,
    this.gamesWonA = 0,
    this.gamesWonB = 0,
    this.status = MatchStatus.pending,
    this.winnerParticipantId,
    this.isDraw = false,
    this.nextMatchId,
    this.nextMatchSlot,
    this.looserNextMatchId,
    this.looserNextMatchSlot,
    DateTime? createdAt,
    this.completedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  bool get isBye => participantAId != null && participantBId == null;

  /// Points attribués au vainqueur / perdant selon les règles standard (victoire=3, nul=1, défaite=0).
  static const int pointsWin = 3;
  static const int pointsDraw = 1;
  static const int pointsLoss = 0;

  Map<String, dynamic> toMap() => {
    'id': id,
    'tournamentId': tournamentId,
    'roundNumber': roundNumber,
    'stageLabel': stageLabel,
    'bracketSlot': bracketSlot.name,
    'groupNumber': groupNumber,
    'tableNumber': tableNumber,
    'position': position,
    'participantAId': participantAId,
    'participantBId': participantBId,
    'bestOf': bestOf.games,
    'gamesWonA': gamesWonA,
    'gamesWonB': gamesWonB,
    'status': status.name,
    'winnerParticipantId': winnerParticipantId,
    'isDraw': isDraw ? 1 : 0,
    'nextMatchId': nextMatchId,
    'nextMatchSlot': nextMatchSlot,
    'looserNextMatchId': looserNextMatchId,
    'looserNextMatchSlot': looserNextMatchSlot,
    'createdAt': createdAt.toIso8601String(),
    'completedAt': completedAt?.toIso8601String(),
  };

  factory TournamentMatch.fromMap(Map<String, dynamic> map) => TournamentMatch(
    id: map['id'] as String,
    tournamentId: map['tournamentId'] as String,
    roundNumber: map['roundNumber'] as int,
    stageLabel: map['stageLabel'] as String? ?? '',
    bracketSlot: BracketSlot.fromName(
      map['bracketSlot'] as String? ?? 'mainBracket',
    ),
    groupNumber: map['groupNumber'] as int?,
    tableNumber: map['tableNumber'] as int?,
    position: map['position'] as int? ?? 0,
    participantAId: map['participantAId'] as String?,
    participantBId: map['participantBId'] as String?,
    bestOf: BestOf.fromGames(map['bestOf'] as int? ?? 3),
    gamesWonA: map['gamesWonA'] as int? ?? 0,
    gamesWonB: map['gamesWonB'] as int? ?? 0,
    status: MatchStatus.fromName(map['status'] as String? ?? 'pending'),
    winnerParticipantId: map['winnerParticipantId'] as String?,
    isDraw: (map['isDraw'] as int? ?? 0) == 1,
    nextMatchId: map['nextMatchId'] as String?,
    nextMatchSlot: map['nextMatchSlot'] as String?,
    looserNextMatchId: map['looserNextMatchId'] as String?,
    looserNextMatchSlot: map['looserNextMatchSlot'] as String?,
    createdAt: DateTime.parse(map['createdAt'] as String),
    completedAt: map['completedAt'] != null
        ? DateTime.parse(map['completedAt'] as String)
        : null,
  );
}
