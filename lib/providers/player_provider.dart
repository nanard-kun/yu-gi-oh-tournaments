import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/deck.dart';
import '../models/enums.dart';
import '../models/player.dart';
import '../repositories/player_repository.dart';

/// Gère la liste des joueurs et leurs decks, avec notifications pour l'UI.
class PlayerProvider extends ChangeNotifier {
  final PlayerRepository _repo = PlayerRepository();
  final Uuid _uuid = const Uuid();

  List<Player> _players = [];
  bool _loading = false;

  List<Player> get players => _players;
  bool get loading => _loading;

  Future<Player?> getPlayerById(String id) => _repo.getPlayerById(id);

  Future<void> loadPlayers() async {
    _loading = true;
    notifyListeners();
    _players = await _repo.getAllPlayers();
    _loading = false;
    notifyListeners();
  }

  Future<Player> createPlayer({
    required String pseudo,
    required String nom,
    required String prenom,
  }) async {
    final player = Player(
      id: _uuid.v4(),
      pseudo: pseudo,
      nom: nom,
      prenom: prenom,
    );
    await _repo.savePlayer(player);
    await loadPlayers();
    return player;
  }

  Future<void> updatePlayer(Player player) async {
    await _repo.updatePlayer(player);
    await loadPlayers();
  }

  Future<void> deletePlayer(String id) async {
    await _repo.deletePlayer(id);
    await loadPlayers();
  }

  Future<Deck> createDeck({
    required String playerId,
    required String name,
    required Era era,
    required String archetype,
    String? photoPath,
  }) async {
    final deck = Deck(
      id: _uuid.v4(),
      playerId: playerId,
      name: name,
      era: era,
      archetype: archetype,
      photoPath: photoPath,
    );
    await _repo.saveDeck(deck);
    await loadPlayers();
    return deck;
  }

  Future<void> updateDeck(Deck deck) async {
    await _repo.updateDeck(deck);
    await loadPlayers();
  }

  Future<void> deleteDeck(String id) async {
    await _repo.deleteDeck(id);
    await loadPlayers();
  }
}
