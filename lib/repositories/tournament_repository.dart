import '../db/database_helper.dart';
import '../models/participant.dart';
import '../models/tournament.dart';
import '../models/tournament_match.dart';

/// Accès aux données des tournois, participants et matchs.
class TournamentRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  // ---------------- Tournaments ----------------

  Future<List<Tournament>> getAllTournaments() async {
    final db = await _dbHelper.database;
    final maps = await db.query('tournaments', orderBy: 'createdAt DESC');
    return maps.map((m) => Tournament.fromMap(m)).toList();
  }

  Future<Tournament?> getTournamentById(String id) async {
    final db = await _dbHelper.database;
    final maps = await db.query(
      'tournaments',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isEmpty) return null;
    return Tournament.fromMap(maps.first);
  }

  Future<void> saveTournament(Tournament tournament) async {
    final db = await _dbHelper.database;
    await db.insert('tournaments', tournament.toMap());
  }

  Future<void> updateTournament(Tournament tournament) async {
    final db = await _dbHelper.database;
    await db.update(
      'tournaments',
      tournament.toMap(),
      where: 'id = ?',
      whereArgs: [tournament.id],
    );
  }

  Future<void> deleteTournament(String id) async {
    final db = await _dbHelper.database;
    await db.delete('matches', where: 'tournamentId = ?', whereArgs: [id]);
    await db.delete('participants', where: 'tournamentId = ?', whereArgs: [id]);
    await db.delete('tournaments', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------- Participants ----------------

  Future<List<Participant>> getParticipants(String tournamentId) async {
    final db = await _dbHelper.database;
    final maps = await db.query(
      'participants',
      where: 'tournamentId = ?',
      whereArgs: [tournamentId],
    );
    return maps.map((m) => Participant.fromMap(m)).toList();
  }

  Future<void> saveParticipant(Participant participant) async {
    final db = await _dbHelper.database;
    await db.insert('participants', participant.toMap());
  }

  Future<void> saveParticipants(List<Participant> participants) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final p in participants) {
      batch.insert('participants', p.toMap());
    }
    await batch.commit(noResult: true);
  }

  Future<void> updateParticipant(Participant participant) async {
    final db = await _dbHelper.database;
    await db.update(
      'participants',
      participant.toMap(),
      where: 'id = ?',
      whereArgs: [participant.id],
    );
  }

  Future<void> updateParticipants(List<Participant> participants) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final p in participants) {
      batch.update(
        'participants',
        p.toMap(),
        where: 'id = ?',
        whereArgs: [p.id],
      );
    }
    await batch.commit(noResult: true);
  }

  // ---------------- Matches ----------------

  Future<List<TournamentMatch>> getMatches(String tournamentId) async {
    final db = await _dbHelper.database;
    final maps = await db.query(
      'matches',
      where: 'tournamentId = ?',
      whereArgs: [tournamentId],
      orderBy: 'roundNumber ASC, position ASC',
    );
    return maps.map((m) => TournamentMatch.fromMap(m)).toList();
  }

  Future<TournamentMatch?> getMatchById(String id) async {
    final db = await _dbHelper.database;
    final maps = await db.query('matches', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return TournamentMatch.fromMap(maps.first);
  }

  Future<void> saveMatch(TournamentMatch match) async {
    final db = await _dbHelper.database;
    await db.insert('matches', match.toMap());
  }

  Future<void> saveMatches(List<TournamentMatch> matches) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final m in matches) {
      batch.insert('matches', m.toMap());
    }
    await batch.commit(noResult: true);
  }

  Future<void> updateMatch(TournamentMatch match) async {
    final db = await _dbHelper.database;
    await db.update(
      'matches',
      match.toMap(),
      where: 'id = ?',
      whereArgs: [match.id],
    );
  }

  Future<void> updateMatches(List<TournamentMatch> matches) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final m in matches) {
      batch.update('matches', m.toMap(), where: 'id = ?', whereArgs: [m.id]);
    }
    await batch.commit(noResult: true);
  }
}
