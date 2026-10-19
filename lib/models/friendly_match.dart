import 'enums.dart';

/// Match joué dans un amical.
class FriendlyMatch {
  final String id;
  final String friendlyId;
  final String participantAId;
  final String participantBId;
  String? deckAId;
  String? deckBId;
  final BestOf bestOf;
  int gamesWonA;
  int gamesWonB;
  bool isDraw;
  String? winnerParticipantId;
  String encounterType;
  final DateTime createdAt;

  FriendlyMatch({
    required this.id,
    required this.friendlyId,
    required this.participantAId,
    required this.participantBId,
    this.deckAId,
    this.deckBId,
    required this.bestOf,
    this.gamesWonA = 0,
    this.gamesWonB = 0,
    this.isDraw = false,
    this.winnerParticipantId,
    required this.encounterType,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    'id': id,
    'friendlyId': friendlyId,
    'participantAId': participantAId,
    'participantBId': participantBId,
    'deckAId': deckAId,
    'deckBId': deckBId,
    'bestOf': bestOf.games,
    'gamesWonA': gamesWonA,
    'gamesWonB': gamesWonB,
    'isDraw': isDraw ? 1 : 0,
    'winnerParticipantId': winnerParticipantId,
    'encounterType': encounterType,
    'createdAt': createdAt.toIso8601String(),
  };

  factory FriendlyMatch.fromMap(Map<String, dynamic> map) => FriendlyMatch(
    id: map['id'] as String,
    friendlyId: map['friendlyId'] as String,
    participantAId: map['participantAId'] as String,
    participantBId: map['participantBId'] as String,
    deckAId: map['deckAId'] as String?,
    deckBId: map['deckBId'] as String?,
    bestOf: BestOf.fromGames(map['bestOf'] as int? ?? 1),
    gamesWonA: map['gamesWonA'] as int? ?? 0,
    gamesWonB: map['gamesWonB'] as int? ?? 0,
    isDraw: (map['isDraw'] as int? ?? 0) == 1,
    winnerParticipantId: map['winnerParticipantId'] as String?,
    encounterType: map['encounterType'] as String? ?? 'Manche',
    createdAt: DateTime.parse(map['createdAt'] as String),
  );
}
