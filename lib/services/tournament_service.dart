import 'dart:math';

import 'package:uuid/uuid.dart';

import '../models/enums.dart';
import '../models/participant.dart';
import '../models/standing_entry.dart';
import '../models/tournament.dart';
import '../models/tournament_match.dart';
import '../repositories/tournament_repository.dart';
import 'tournament_engine/ladder_engine.dart';
import 'tournament_engine/swiss_engine.dart';
import 'tournament_engine/tournament_engine_factory.dart';
import 'tournament_engine/worldcup_engine.dart';

/// Description d'un participant à inscrire lors de la création d'un tournoi.
class ParticipantSelection {
  final String playerId;
  final String? deckId;
  final String? adHocDeckName;
  ParticipantSelection({
    required this.playerId,
    this.deckId,
    this.adHocDeckName,
  });
}

/// Service central orchestrant la création et la progression des tournois, quel que
/// soit leur format. Fait le lien entre les moteurs de règles (stateless) et la
/// persistance (TournamentRepository).
class TournamentService {
  final TournamentRepository _repo = TournamentRepository();
  final Uuid _uuid = const Uuid();
  final Random _random = Random();

  static const List<TournamentFormat> _allFormats = TournamentFormat.values;
  static const List<Era> _allEras = Era.values;

  TournamentFormat pickRandomFormat() =>
      _allFormats[_random.nextInt(_allFormats.length)];
  Era pickRandomEra() => _allEras[_random.nextInt(_allEras.length)];

  Future<Tournament> createTournament({
    required String name,
    required TournamentFormat format,
    required Era era,
    required BestOf bestOf,
    required List<ParticipantSelection> selections,
    bool doubleRoundRobin = false,
    int? ladderTotalRounds,
    int? worldCupGroupCount,
    int? worldCupQualifiersPerGroup,
    bool randomizeSeeding = false,
  }) async {
    final tournament = Tournament(
      id: _uuid.v4(),
      name: name,
      format: format,
      status: TournamentStatus.active,
      era: era,
      bestOf: bestOf,
      doubleRoundRobin: doubleRoundRobin,
      ladderTotalRounds: ladderTotalRounds,
      worldCupGroupCount: worldCupGroupCount,
      worldCupQualifiersPerGroup: worldCupQualifiersPerGroup,
    );

    if (format == TournamentFormat.worldCup &&
        selections.length != 8 &&
        selections.length != 16) {
      throw ArgumentError(
        'Le format Poule ne supporte que 8 ou 16 joueurs (reçu: ${selections.length}).',
      );
    }

    await _repo.saveTournament(tournament);

    final List<ParticipantSelection> order = List.of(selections);
    if (randomizeSeeding) order.shuffle(_random);

    final participants = <Participant>[];
    for (int i = 0; i < order.length; i++) {
      final s = order[i];
      participants.add(
        Participant(
          id: _uuid.v4(),
          tournamentId: tournament.id,
          playerId: s.playerId,
          deckId: s.deckId,
          adHocDeckName: s.adHocDeckName,
          seed: i + 1,
        ),
      );
    }
    await _repo.saveParticipants(participants);

    final engine = TournamentEngineFactory.forFormat(format);
    final matches = engine.generateInitialMatches(tournament, participants);
    if (format == TournamentFormat.worldCup) {
      await _repo.updateParticipants(participants);
    }
    if (matches.isNotEmpty) await _repo.saveMatches(matches);

    return tournament;
  }

  Future<List<Tournament>> getAllTournaments() => _repo.getAllTournaments();

  Future<List<Participant>> getParticipants(String tournamentId) =>
      _repo.getParticipants(tournamentId);

  Future<List<TournamentMatch>> getMatches(String tournamentId) =>
      _repo.getMatches(tournamentId);

  Future<void> updateParticipantDeck({
    required Participant participant,
    String? deckId,
  }) async {
    participant.deckId = deckId;
    if (deckId != null) {
      participant.adHocDeckName = null;
    }
    await _repo.updateParticipant(participant);
  }

  Future<List<StandingEntry>> getStandings(Tournament tournament) async {
    final participants = await _repo.getParticipants(tournament.id);
    final matches = await _repo.getMatches(tournament.id);
    final engine = TournamentEngineFactory.forFormat(tournament.format);
    final standings = engine.computeStandings(tournament, participants, matches);
    return _applyDroppedOrdering(standings, participants);
  }

  /// Repousse les joueurs ayant abandonné en fin de classement (quel que soit leur score
  /// figé au moment de l'abandon), et renumérote les rangs en conséquence.
  List<StandingEntry> _applyDroppedOrdering(
    List<StandingEntry> standings,
    List<Participant> participants,
  ) {
    final Set<String> droppedIds = {
      for (final p in participants)
        if (p.dropped) p.id,
    };
    if (droppedIds.isEmpty) return standings;

    final active = standings
        .where((s) => !droppedIds.contains(s.participantId))
        .toList();
    final dropped = standings
        .where((s) => droppedIds.contains(s.participantId))
        .toList();
    final reordered = [...active, ...dropped];
    for (int i = 0; i < reordered.length; i++) {
      reordered[i].rank = i + 1;
      if (droppedIds.contains(reordered[i].participantId)) {
        final existingNote = reordered[i].note;
        reordered[i].note = (existingNote == null || existingNote.isEmpty)
            ? 'Abandon'
            : '$existingNote • Abandon';
      }
    }
    return reordered;
  }

  /// Marque un participant comme ayant abandonné (drop) : plus jamais re-pairé dans les
  /// prochains rounds, et tous ses matchs restants (déjà planifiés mais non joués) sont
  /// perdus par forfait au profit de son adversaire. Fonctionne pour tous les formats.
  Future<void> dropParticipant({
    required Tournament tournament,
    required Participant participant,
  }) async {
    participant.dropped = true;
    participant.droppedAtRound = tournament.currentRoundNumber;
    await _repo.updateParticipant(participant);
    await _autoForfeitDroppedMatches(tournament);
  }

  /// Force la défaite par forfait de tout match en attente impliquant un joueur ayant
  /// abandonné, tant que l'adversaire est connu. Réutilise le pipeline [reportResult]
  /// existant (mise à jour + progression du tournoi) pour rester cohérent avec chaque
  /// moteur de format (avancement de bracket, round suisse suivant, mouvements de ladder...).
  Future<void> _autoForfeitDroppedMatches(Tournament tournament) async {
    bool changed = true;
    while (changed) {
      changed = false;
      final participants = await _repo.getParticipants(tournament.id);
      final droppedIds = participants
          .where((p) => p.dropped)
          .map((p) => p.id)
          .toSet();
      if (droppedIds.isEmpty) break;

      final matches = await _repo.getMatches(tournament.id);
      TournamentMatch? target;
      for (final m in matches) {
        if (m.status != MatchStatus.pending) continue;
        if (m.participantAId == null || m.participantBId == null) continue;
        final aDropped = droppedIds.contains(m.participantAId);
        final bDropped = droppedIds.contains(m.participantBId);
        if (aDropped == bDropped) continue; // ni l'un ni l'autre, ou les deux : ignoré
        target = m;
        break;
      }
      if (target == null) break;

      final aDropped = droppedIds.contains(target.participantAId);
      final gamesToWin = tournament.bestOf.gamesToWin;
      final latestTournament = await _repo.getTournamentById(tournament.id) ?? tournament;
      await reportResult(
        tournament: latestTournament,
        match: target,
        gamesA: aDropped ? 0 : gamesToWin,
        gamesB: aDropped ? gamesToWin : 0,
      );
      changed = true;
    }
  }

  /// Enregistre le résultat d'un match et déclenche la progression automatique du tournoi
  /// (génération du round suisse suivant, transition vers le Top, mouvements de ladder,
  /// passage en phase finale de coupe du monde...).
  Future<void> reportResult({
    required Tournament tournament,
    required TournamentMatch match,
    required int gamesA,
    required int gamesB,
    bool isDraw = false,
  }) async {
    final participants = await _repo.getParticipants(tournament.id);
    final allMatches = await _repo.getMatches(tournament.id);
    final engine = TournamentEngineFactory.forFormat(tournament.format);

    final result = engine.reportResult(
      tournament: tournament,
      participants: participants,
      allMatches: allMatches,
      match: match,
      gamesA: gamesA,
      gamesB: gamesB,
      isDraw: isDraw,
    );

    if (result.matchesToUpdate.isNotEmpty)
      await _repo.updateMatches(result.matchesToUpdate);
    if (result.matchesToCreate.isNotEmpty)
      await _repo.saveMatches(result.matchesToCreate);
    if (result.participantsToUpdate.isNotEmpty) {
      await _repo.updateParticipants(result.participantsToUpdate);
    }
    if (result.tournamentUpdate != null)
      await _repo.updateTournament(result.tournamentUpdate!);

    // Recharge l'état complet après écriture pour les vérifications de progression.
    final refreshedMatches = await _repo.getMatches(tournament.id);
    final refreshedParticipants = await _repo.getParticipants(tournament.id);

    switch (tournament.format) {
      case TournamentFormat.swiss:
        await _progressSwiss(
          tournament,
          refreshedParticipants,
          refreshedMatches,
        );
        break;
      case TournamentFormat.ladder:
        await _progressLadder(tournament, refreshedMatches);
        break;
      case TournamentFormat.worldCup:
        await _progressWorldCup(
          tournament,
          refreshedParticipants,
          refreshedMatches,
        );
        break;
      default:
        break;
    }
  }

  Future<void> _progressSwiss(
    Tournament tournament,
    List<Participant> participants,
    List<TournamentMatch> matches,
  ) async {
    if (tournament.swissTopStarted) return;

    final swissMatches = matches
        .where((m) => m.bracketSlot == BracketSlot.group)
        .toList();
    final currentRoundMatches = swissMatches
        .where((m) => m.roundNumber == tournament.currentRoundNumber)
        .toList();
    if (currentRoundMatches.isEmpty ||
        !currentRoundMatches.every((m) => m.status == MatchStatus.completed)) {
      return; // round courant pas terminé
    }

    final engine = SwissEngine();
    if (engine.shouldEndSwissPhase(participants, swissMatches)) {
      final result = engine.startTopPhase(
        tournament,
        participants,
        swissMatches,
      );
      if (result.participantsToUpdate.isNotEmpty) {
        await _repo.updateParticipants(result.participantsToUpdate);
      }
      if (result.matchesToCreate.isNotEmpty)
        await _repo.saveMatches(result.matchesToCreate);
      if (result.tournamentUpdate != null)
        await _repo.updateTournament(result.tournamentUpdate!);
    } else {
      final nextRound = tournament.currentRoundNumber + 1;
      final nextMatches = engine.generateNextSwissRound(
        tournament,
        participants,
        swissMatches,
        nextRound,
      );
      await _repo.saveMatches(nextMatches);
      tournament.currentRoundNumber = nextRound;
      await _repo.updateTournament(tournament);
    }
  }

  Future<void> _progressLadder(
    Tournament tournament,
    List<TournamentMatch> matches,
  ) async {
    final currentRoundMatches = matches
        .where((m) => m.roundNumber == tournament.currentRoundNumber)
        .toList();
    if (currentRoundMatches.isEmpty ||
        !currentRoundMatches.every((m) => m.status == MatchStatus.completed)) {
      return;
    }
    final totalRounds = tournament.ladderTotalRounds ?? 1;
    if (tournament.currentRoundNumber >= totalRounds) {
      return; // dernier round joué : le classement final se lit directement dessus.
    }

    final engine = LadderEngine();
    final nextRound = tournament.currentRoundNumber + 1;
    final nextMatches = engine.generateNextLadderRound(
      tournament,
      currentRoundMatches,
      nextRound,
    );
    await _repo.saveMatches(nextMatches);
    tournament.currentRoundNumber = nextRound;
    await _repo.updateTournament(tournament);
  }

  Future<void> _progressWorldCup(
    Tournament tournament,
    List<Participant> participants,
    List<TournamentMatch> matches,
  ) async {
    final engine = WorldCupEngine();
    final finalMatchesExist = matches.any(
      (m) => m.bracketSlot != BracketSlot.group,
    );
    if (finalMatchesExist) return;

    if (engine.groupPhaseComplete(matches)) {
      final groupMatches = matches
          .where((m) => m.bracketSlot == BracketSlot.group)
          .toList();
      final result = engine.startFinalPhase(
        tournament,
        participants,
        groupMatches,
      );
      if (result.participantsToUpdate.isNotEmpty) {
        await _repo.updateParticipants(result.participantsToUpdate);
      }
      if (result.matchesToCreate.isNotEmpty)
        await _repo.saveMatches(result.matchesToCreate);
    }
  }

  Future<void> pauseTournament(Tournament tournament) async {
    tournament.status = TournamentStatus.paused;
    await _repo.updateTournament(tournament);
  }

  Future<void> resumeTournament(Tournament tournament) async {
    tournament.status = TournamentStatus.active;
    await _repo.updateTournament(tournament);
  }

  Future<void> closeTournament(Tournament tournament) async {
    tournament.status = TournamentStatus.closed;
    tournament.closedAt = DateTime.now();
    await _repo.updateTournament(tournament);
  }

  Future<void> deleteTournament(String id) => _repo.deleteTournament(id);
}
