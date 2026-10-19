import 'deck.dart';

/// Un joueur enregistré dans l'application.
class Player {
  final String id;
  String pseudo;
  String nom;
  String prenom;
  final DateTime createdAt;

  /// Liste des decks du joueur (chargée séparément et attachée ici pour l'UI).
  List<Deck> decks;

  Player({
    required this.id,
    required this.pseudo,
    required this.nom,
    required this.prenom,
    DateTime? createdAt,
    List<Deck>? decks,
  }) : createdAt = createdAt ?? DateTime.now(),
       decks = decks ?? [];

  String get fullName => '$prenom $nom';

  Player copyWith({String? pseudo, String? nom, String? prenom}) => Player(
    id: id,
    pseudo: pseudo ?? this.pseudo,
    nom: nom ?? this.nom,
    prenom: prenom ?? this.prenom,
    createdAt: createdAt,
    decks: decks,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'pseudo': pseudo,
    'nom': nom,
    'prenom': prenom,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Player.fromMap(Map<String, dynamic> map) => Player(
    id: map['id'] as String,
    pseudo: map['pseudo'] as String,
    nom: map['nom'] as String,
    prenom: map['prenom'] as String,
    createdAt: DateTime.parse(map['createdAt'] as String),
  );
}
