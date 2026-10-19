import 'package:uuid/uuid.dart';

import '../models/enums.dart';
import '../models/friendly.dart';
import '../models/friendly_match.dart';
import '../models/friendly_participant.dart';
import '../repositories/friendly_repository.dart';

class FriendlyParticipantSelection {
  final String playerId;
  final String? deckId;
  final String? adHocDeckName;

  FriendlyParticipantSelection({
    required this.playerId,
    this.deckId,
    this.adHocDeckName,
  });
}

class FriendlyStandingEntry {
  final String participantId;
  int wins = 0;
  int draws = 0;
  int losses = 0;

  FriendlyStandingEntry(this.participantId);
}

/// Service des amicaux : création, ajout de joueurs, enregistrement des résultats.
class FriendlyService {
  final FriendlyRepository _repo = FriendlyRepository();
  final Uuid _uuid = const Uuid();

  Future<List<Friendly>> getAllFriendlies() => _repo.getAllFriendlies();
  Future<Friendly?> getFriendlyById(String id) => _repo.getFriendlyById(id);
  Future<List<FriendlyParticipant>> getParticipants(String friendlyId) =>
      _repo.getParticipants(friendlyId);
  Future<List<FriendlyMatch>> getMatches(String friendlyId) =>
      _repo.getMatches(friendlyId);

  Future<Friendly> createFriendly({
    required String name,
    required Era era,
    required List<FriendlyParticipantSelection> selections,
  }) async {
    if (selections.length < 2) {
      throw ArgumentError('Il faut au moins 2 joueurs pour créer un amical.');
    }
    final friendly = Friendly(
      id: _uuid.v4(),
      name: name,
      era: era,
      status: FriendlyStatus.active,
    );
    await _repo.saveFriendly(friendly);
    final participants = selections
        .map(
          (s) => FriendlyParticipant(
            id: _uuid.v4(),
            friendlyId: friendly.id,
            playerId: s.playerId,
            deckId: s.deckId,
            adHocDeckName: s.adHocDeckName,
          ),
        )
        .toList();
    await _repo.saveParticipants(participants);
    return friendly;
  }

  Future<void> addParticipant({
    required Friendly friendly,
    required String playerId,
    String? deckId,
    String? adHocDeckName,
  }) async {
    final participants = await _repo.getParticipants(friendly.id);
    if (participants.any((p) => p.playerId == playerId)) {
      throw ArgumentError('Ce joueur est déjà présent dans cet amical.');
    }
    await _repo.saveParticipant(
      FriendlyParticipant(
        id: _uuid.v4(),
        friendlyId: friendly.id,
        playerId: playerId,
        deckId: deckId,
        adHocDeckName: adHocDeckName,
      ),
    );
  }

  Future<void> setParticipantDeck({
    required FriendlyParticipant participant,
    String? deckId,
  }) async {
    participant.deckId = deckId;
    if (deckId != null) {
      participant.adHocDeckName = null;
    }
    await _repo.updateParticipant(participant);
  }

  Future<void> recordSingleMatch({
    required Friendly friendly,
    required FriendlyParticipant participantA,
    required FriendlyParticipant participantB,
    required int outcome,
    String? deckAId,
    String? deckBId,
  }) async {
    if (outcome < -1 || outcome > 1) {
      throw ArgumentError('Issue invalide.');
    }
    final isDraw = outcome == 0;
    await _repo.saveMatch(
      FriendlyMatch(
        id: _uuid.v4(),
        friendlyId: friendly.id,
        participantAId: participantA.id,
        participantBId: participantB.id,
        deckAId: deckAId,
        deckBId: deckBId,
        bestOf: BestOf.bo1,
        gamesWonA: outcome == 1 ? 1 : 0,
        gamesWonB: outcome == -1 ? 1 : 0,
        isDraw: isDraw,
        winnerParticipantId: isDraw
            ? null
            : (outcome == 1 ? participantA.id : participantB.id),
        encounterType: 'Manche',
      ),
    );
  }

  Future<void> recordBo3Match({
    required Friendly friendly,
    required FriendlyParticipant participantA,
    required FriendlyParticipant participantB,
    required int gamesA,
    required int gamesB,
    String? deckAId,
    String? deckBId,
  }) async {
    if (gamesA < 0 || gamesB < 0) {
      throw ArgumentError('Score invalide.');
    }
    if (gamesA == gamesB) {
      throw ArgumentError('Un BO3 ne peut pas finir à égalité.');
    }
    if (gamesA > 2 || gamesB > 2) {
      throw ArgumentError('Un BO3 est limité à 2 manches gagnées.');
    }
    final winner = gamesA > gamesB ? participantA.id : participantB.id;
    await _repo.saveMatch(
      FriendlyMatch(
        id: _uuid.v4(),
        friendlyId: friendly.id,
        participantAId: participantA.id,
        participantBId: participantB.id,
        deckAId: deckAId,
        deckBId: deckBId,
        bestOf: BestOf.bo3,
        gamesWonA: gamesA,
        gamesWonB: gamesB,
        winnerParticipantId: winner,
        encounterType: 'Match BO3',
      ),
    );
  }

  Future<List<FriendlyStandingEntry>> getStandings(String friendlyId) async {
    final participants = await _repo.getParticipants(friendlyId);
    final matches = await _repo.getMatches(friendlyId);
    final standings = <String, FriendlyStandingEntry>{
      for (final p in participants) p.id: FriendlyStandingEntry(p.id),
    };

    for (final m in matches) {
      final a = standings[m.participantAId];
      final b = standings[m.participantBId];
      if (a == null || b == null) continue;

      if (m.isDraw) {
        a.draws++;
        b.draws++;
      } else if (m.winnerParticipantId == m.participantAId) {
        a.wins++;
        b.losses++;
      } else if (m.winnerParticipantId == m.participantBId) {
        b.wins++;
        a.losses++;
      }
    }
    return standings.values.toList();
  }

  Future<void> closeFriendly(Friendly friendly) async {
    friendly.status = FriendlyStatus.closed;
    friendly.closedAt = DateTime.now();
    await _repo.updateFriendly(friendly);
  }

  Future<void> deleteFriendly(String id) => _repo.deleteFriendly(id);
}
