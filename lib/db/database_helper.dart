import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Point d'accès unique à la base SQLite de l'application.
class DatabaseHelper {
  DatabaseHelper._internal();
  static final DatabaseHelper instance = DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    // Sur Windows/Linux/macOS desktop, sqflite nécessite le FFI backend.
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final Directory documentsDir = await getApplicationDocumentsDirectory();
    final String dbDir = p.join(documentsDir.path, 'yugioh_tournaments');
    await Directory(dbDir).create(recursive: true);
    final String dbPath = p.join(dbDir, 'yugioh_tournaments.db');

    return openDatabase(
      dbPath,
      version: 4,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE players (
        id TEXT PRIMARY KEY,
        pseudo TEXT NOT NULL,
        nom TEXT NOT NULL,
        prenom TEXT NOT NULL,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE decks (
        id TEXT PRIMARY KEY,
        playerId TEXT NOT NULL,
        name TEXT NOT NULL,
        era TEXT NOT NULL,
        archetype TEXT,
        photoPath TEXT,
        createdAt TEXT NOT NULL,
        FOREIGN KEY (playerId) REFERENCES players (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE tournaments (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        format TEXT NOT NULL,
        status TEXT NOT NULL,
        era TEXT NOT NULL,
        bestOf INTEGER NOT NULL,
        doubleRoundRobin INTEGER NOT NULL DEFAULT 0,
        ladderTotalRounds INTEGER,
        worldCupGroupCount INTEGER,
        worldCupQualifiersPerGroup INTEGER,
        currentRoundNumber INTEGER NOT NULL DEFAULT 1,
        swissTopStarted INTEGER NOT NULL DEFAULT 0,
        createdAt TEXT NOT NULL,
        closedAt TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE participants (
        id TEXT PRIMARY KEY,
        tournamentId TEXT NOT NULL,
        playerId TEXT NOT NULL,
        deckId TEXT,
        adHocDeckName TEXT,
        seed INTEGER,
        groupNumber INTEGER,
        currentTable INTEGER,
        eliminated INTEGER NOT NULL DEFAULT 0,
        dropped INTEGER NOT NULL DEFAULT 0,
        droppedAtRound INTEGER,
        FOREIGN KEY (tournamentId) REFERENCES tournaments (id) ON DELETE CASCADE,
        FOREIGN KEY (playerId) REFERENCES players (id)
      )
    ''');

    await db.execute('''
      CREATE TABLE matches (
        id TEXT PRIMARY KEY,
        tournamentId TEXT NOT NULL,
        roundNumber INTEGER NOT NULL,
        stageLabel TEXT,
        bracketSlot TEXT NOT NULL,
        groupNumber INTEGER,
        tableNumber INTEGER,
        position INTEGER NOT NULL DEFAULT 0,
        participantAId TEXT,
        participantBId TEXT,
        bestOf INTEGER NOT NULL,
        gamesWonA INTEGER NOT NULL DEFAULT 0,
        gamesWonB INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL,
        winnerParticipantId TEXT,
        isDraw INTEGER NOT NULL DEFAULT 0,
        nextMatchId TEXT,
        nextMatchSlot TEXT,
        looserNextMatchId TEXT,
        looserNextMatchSlot TEXT,
        createdAt TEXT NOT NULL,
        completedAt TEXT,
        FOREIGN KEY (tournamentId) REFERENCES tournaments (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('CREATE INDEX idx_decks_playerId ON decks (playerId)');
    await db.execute(
      'CREATE INDEX idx_participants_tournamentId ON participants (tournamentId)',
    );
    await db.execute(
      'CREATE INDEX idx_matches_tournamentId ON matches (tournamentId)',
    );
    await _createFriendlyTables(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createFriendlyTables(db);
    }
    if (oldVersion < 3) {
      await _addColumnIfMissing(db, 'friendly_matches', 'deckAId', 'TEXT');
      await _addColumnIfMissing(db, 'friendly_matches', 'deckBId', 'TEXT');
    }
    if (oldVersion < 4) {
      await _addColumnIfMissing(db, 'participants', 'droppedAtRound', 'INTEGER');
    }
  }

  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String type,
  ) async {
    final cols = await db.rawQuery('PRAGMA table_info($table)');
    final exists = cols.any((c) => c['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $type');
    }
  }

  Future<void> _createFriendlyTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS friendlies (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        era TEXT NOT NULL,
        status TEXT NOT NULL,
        createdAt TEXT NOT NULL,
        closedAt TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS friendly_participants (
        id TEXT PRIMARY KEY,
        friendlyId TEXT NOT NULL,
        playerId TEXT NOT NULL,
        deckId TEXT,
        adHocDeckName TEXT,
        FOREIGN KEY (friendlyId) REFERENCES friendlies (id) ON DELETE CASCADE,
        FOREIGN KEY (playerId) REFERENCES players (id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS friendly_matches (
        id TEXT PRIMARY KEY,
        friendlyId TEXT NOT NULL,
        participantAId TEXT NOT NULL,
        participantBId TEXT NOT NULL,
        deckAId TEXT,
        deckBId TEXT,
        bestOf INTEGER NOT NULL,
        gamesWonA INTEGER NOT NULL DEFAULT 0,
        gamesWonB INTEGER NOT NULL DEFAULT 0,
        isDraw INTEGER NOT NULL DEFAULT 0,
        winnerParticipantId TEXT,
        encounterType TEXT NOT NULL,
        createdAt TEXT NOT NULL,
        FOREIGN KEY (friendlyId) REFERENCES friendlies (id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_friendly_participants_friendlyId ON friendly_participants (friendlyId)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_friendly_matches_friendlyId ON friendly_matches (friendlyId)',
    );
  }

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }

  /// Supprime complètement la base (utilisé par l'import pour remplacement total).
  Future<void> wipeAllData() async {
    final db = await database;
    await db.delete('matches');
    await db.delete('participants');
    await db.delete('tournaments');
    await db.delete('friendly_matches');
    await db.delete('friendly_participants');
    await db.delete('friendlies');
    await db.delete('decks');
    await db.delete('players');
  }
}
