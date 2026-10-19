import '../db/database_helper.dart';
import '../models/deck.dart';
import '../models/player.dart';

/// Accès aux données des joueurs et de leurs decks.
class PlayerRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  Future<List<Player>> getAllPlayers() async {
    final db = await _dbHelper.database;
    final playerMaps = await db.query(
      'players',
      orderBy: 'pseudo COLLATE NOCASE ASC',
    );
    final players = playerMaps.map((m) => Player.fromMap(m)).toList();

    final deckMaps = await db.query('decks', orderBy: 'createdAt ASC');
    final allDecks = deckMaps.map((m) => Deck.fromMap(m)).toList();

    for (final player in players) {
      player.decks = allDecks.where((d) => d.playerId == player.id).toList();
    }
    return players;
  }

  Future<Player?> getPlayerById(String id) async {
    final db = await _dbHelper.database;
    final maps = await db.query('players', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    final player = Player.fromMap(maps.first);
    player.decks = await getDecksForPlayer(id);
    return player;
  }

  Future<List<Deck>> getDecksForPlayer(String playerId) async {
    final db = await _dbHelper.database;
    final maps = await db.query(
      'decks',
      where: 'playerId = ?',
      whereArgs: [playerId],
      orderBy: 'createdAt ASC',
    );
    return maps.map((m) => Deck.fromMap(m)).toList();
  }

  Future<Deck?> getDeckById(String deckId) async {
    final db = await _dbHelper.database;
    final maps = await db.query('decks', where: 'id = ?', whereArgs: [deckId]);
    if (maps.isEmpty) return null;
    return Deck.fromMap(maps.first);
  }

  Future<void> savePlayer(Player player) async {
    final db = await _dbHelper.database;
    await db.insert('players', player.toMap());
  }

  Future<void> updatePlayer(Player player) async {
    final db = await _dbHelper.database;
    await db.update(
      'players',
      player.toMap(),
      where: 'id = ?',
      whereArgs: [player.id],
    );
  }

  Future<void> deletePlayer(String id) async {
    final db = await _dbHelper.database;
    await db.delete('decks', where: 'playerId = ?', whereArgs: [id]);
    await db.delete('players', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> saveDeck(Deck deck) async {
    final db = await _dbHelper.database;
    await db.insert('decks', deck.toMap());
  }

  Future<void> updateDeck(Deck deck) async {
    final db = await _dbHelper.database;
    await db.update(
      'decks',
      deck.toMap(),
      where: 'id = ?',
      whereArgs: [deck.id],
    );
  }

  Future<void> deleteDeck(String id) async {
    final db = await _dbHelper.database;
    await db.delete('decks', where: 'id = ?', whereArgs: [id]);
  }
}
