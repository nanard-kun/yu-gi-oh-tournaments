/// Participant d'un amical (joueur + deck optionnel).
class FriendlyParticipant {
  final String id;
  final String friendlyId;
  final String playerId;
  String? deckId;
  String? adHocDeckName;

  FriendlyParticipant({
    required this.id,
    required this.friendlyId,
    required this.playerId,
    this.deckId,
    this.adHocDeckName,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'friendlyId': friendlyId,
    'playerId': playerId,
    'deckId': deckId,
    'adHocDeckName': adHocDeckName,
  };

  factory FriendlyParticipant.fromMap(Map<String, dynamic> map) =>
      FriendlyParticipant(
        id: map['id'] as String,
        friendlyId: map['friendlyId'] as String,
        playerId: map['playerId'] as String,
        deckId: map['deckId'] as String?,
        adHocDeckName: map['adHocDeckName'] as String?,
      );
}
