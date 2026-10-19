/// Un participant à un tournoi : lie un joueur (et éventuellement un deck) à un tournoi donné.
class Participant {
  final String id;
  final String tournamentId;
  final String playerId;

  /// Deck utilisé pour ce tournoi (peut être nul si non renseigné).
  String? deckId;

  /// Nom libre du deck si créé à la volée sans être sauvegardé comme deck complet.
  String? adHocDeckName;

  /// Position d'entrée (seed) utilisée pour générer les pairings de Top/Bracket.
  int? seed;

  /// Numéro de groupe/poule pour le format Coupe du monde.
  int? groupNumber;

  /// Numéro de table courant pour le format Montée/Descente.
  int? currentTable;

  /// Indique si le joueur a été éliminé (bracket / looser bracket).
  bool eliminated;

  /// Indique si le joueur a abandonné (forfait) en cours de tournoi.
  bool dropped;

  /// Round auquel l'abandon a eu lieu (pour affichage historique correct : le joueur reste
  /// classé normalement sur les rounds antérieurs à son abandon).
  int? droppedAtRound;

  Participant({
    required this.id,
    required this.tournamentId,
    required this.playerId,
    this.deckId,
    this.adHocDeckName,
    this.seed,
    this.groupNumber,
    this.currentTable,
    this.eliminated = false,
    this.dropped = false,
    this.droppedAtRound,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'tournamentId': tournamentId,
    'playerId': playerId,
    'deckId': deckId,
    'adHocDeckName': adHocDeckName,
    'seed': seed,
    'groupNumber': groupNumber,
    'currentTable': currentTable,
    'eliminated': eliminated ? 1 : 0,
    'dropped': dropped ? 1 : 0,
    'droppedAtRound': droppedAtRound,
  };

  factory Participant.fromMap(Map<String, dynamic> map) => Participant(
    id: map['id'] as String,
    tournamentId: map['tournamentId'] as String,
    playerId: map['playerId'] as String,
    deckId: map['deckId'] as String?,
    adHocDeckName: map['adHocDeckName'] as String?,
    seed: map['seed'] as int?,
    groupNumber: map['groupNumber'] as int?,
    currentTable: map['currentTable'] as int?,
    eliminated: (map['eliminated'] as int? ?? 0) == 1,
    dropped: (map['dropped'] as int? ?? 0) == 1,
    droppedAtRound: map['droppedAtRound'] as int?,
  );
}
