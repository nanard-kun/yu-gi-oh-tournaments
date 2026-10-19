import '../db/database_helper.dart';
import '../models/friendly.dart';
import '../models/friendly_match.dart';
import '../models/friendly_participant.dart';

/// Accès aux données des amicaux, participants et matchs.
class FriendlyRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  Future<List<Friendly>> getAllFriendlies() async {
    final db = await _dbHelper.database;
    final maps = await db.query('friendlies', orderBy: 'createdAt DESC');
    return maps.map((m) => Friendly.fromMap(m)).toList();
  }

  Future<Friendly?> getFriendlyById(String id) async {
    final db = await _dbHelper.database;
    final maps = await db.query('friendlies', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return Friendly.fromMap(maps.first);
  }

  Future<void> saveFriendly(Friendly friendly) async {
    final db = await _dbHelper.database;
    await db.insert('friendlies', friendly.toMap());
  }

  Future<void> updateFriendly(Friendly friendly) async {
    final db = await _dbHelper.database;
    await db.update(
      'friendlies',
      friendly.toMap(),
      where: 'id = ?',
      whereArgs: [friendly.id],
    );
  }

  Future<void> deleteFriendly(String id) async {
    final db = await _dbHelper.database;
    await db.delete(
      'friendly_matches',
      where: 'friendlyId = ?',
      whereArgs: [id],
    );
    await db.delete(
      'friendly_participants',
      where: 'friendlyId = ?',
      whereArgs: [id],
    );
    await db.delete('friendlies', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<FriendlyParticipant>> getParticipants(String friendlyId) async {
    final db = await _dbHelper.database;
    final maps = await db.query(
      'friendly_participants',
      where: 'friendlyId = ?',
      whereArgs: [friendlyId],
      orderBy: 'rowid ASC',
    );
    return maps.map((m) => FriendlyParticipant.fromMap(m)).toList();
  }

  Future<void> saveParticipants(List<FriendlyParticipant> participants) async {
    if (participants.isEmpty) return;
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final p in participants) {
      batch.insert('friendly_participants', p.toMap());
    }
    await batch.commit(noResult: true);
  }

  Future<void> saveParticipant(FriendlyParticipant participant) async {
    final db = await _dbHelper.database;
    await db.insert('friendly_participants', participant.toMap());
  }

  Future<void> updateParticipant(FriendlyParticipant participant) async {
    final db = await _dbHelper.database;
    await db.update(
      'friendly_participants',
      participant.toMap(),
      where: 'id = ?',
      whereArgs: [participant.id],
    );
  }

  Future<List<FriendlyMatch>> getMatches(String friendlyId) async {
    final db = await _dbHelper.database;
    final maps = await db.query(
      'friendly_matches',
      where: 'friendlyId = ?',
      whereArgs: [friendlyId],
      orderBy: 'createdAt ASC',
    );
    return maps.map((m) => FriendlyMatch.fromMap(m)).toList();
  }

  Future<void> saveMatch(FriendlyMatch match) async {
    final db = await _dbHelper.database;
    await db.insert('friendly_matches', match.toMap());
  }
}
