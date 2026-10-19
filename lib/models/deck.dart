import 'enums.dart';

/// Un deck appartenant à un joueur.
class Deck {
  final String id;
  final String playerId;
  String name;
  Era era;
  String archetype;

  /// Chemin local vers la photo du deck (fichier sur le disque de l'appareil).
  String? photoPath;
  final DateTime createdAt;

  Deck({
    required this.id,
    required this.playerId,
    required this.name,
    required this.era,
    required this.archetype,
    this.photoPath,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Deck copyWith({
    String? name,
    Era? era,
    String? archetype,
    String? photoPath,
    bool clearPhoto = false,
  }) {
    return Deck(
      id: id,
      playerId: playerId,
      name: name ?? this.name,
      era: era ?? this.era,
      archetype: archetype ?? this.archetype,
      photoPath: clearPhoto ? null : (photoPath ?? this.photoPath),
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'playerId': playerId,
    'name': name,
    'era': era.name,
    'archetype': archetype,
    'photoPath': photoPath,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Deck.fromMap(Map<String, dynamic> map) => Deck(
    id: map['id'] as String,
    playerId: map['playerId'] as String,
    name: map['name'] as String,
    era: Era.fromName(map['era'] as String),
    archetype: map['archetype'] as String? ?? '',
    photoPath: map['photoPath'] as String?,
    createdAt: DateTime.parse(map['createdAt'] as String),
  );
}
