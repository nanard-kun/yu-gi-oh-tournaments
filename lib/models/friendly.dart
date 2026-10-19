import 'enums.dart';

/// Session de matchs amicaux : sans classement de tournoi, résultats illimités.
class Friendly {
  final String id;
  String name;
  Era era;
  FriendlyStatus status;
  final DateTime createdAt;
  DateTime? closedAt;

  Friendly({
    required this.id,
    required this.name,
    required this.era,
    this.status = FriendlyStatus.active,
    DateTime? createdAt,
    this.closedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'era': era.name,
    'status': status.name,
    'createdAt': createdAt.toIso8601String(),
    'closedAt': closedAt?.toIso8601String(),
  };

  factory Friendly.fromMap(Map<String, dynamic> map) => Friendly(
    id: map['id'] as String,
    name: map['name'] as String,
    era: Era.fromName(map['era'] as String),
    status: FriendlyStatus.fromName(map['status'] as String? ?? 'active'),
    createdAt: DateTime.parse(map['createdAt'] as String),
    closedAt: map['closedAt'] != null
        ? DateTime.parse(map['closedAt'] as String)
        : null,
  );
}
