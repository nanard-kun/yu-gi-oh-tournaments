import 'package:flutter/foundation.dart';

import '../models/enums.dart';
import '../models/participant.dart';
import '../models/standing_entry.dart';
import '../models/tournament.dart';
import '../models/tournament_match.dart';
import '../services/tournament_service.dart';

/// Gère la liste des tournois et l'état du tournoi actuellement consulté.
class TournamentProvider extends ChangeNotifier {
  final TournamentService _service = TournamentService();

  List<Tournament> _tournaments = [];
  bool _loading = false;

  List<Tournament> get tournaments => _tournaments;
  bool get loading => _loading;

  TournamentService get service => _service;

  Future<void> loadTournaments() async {
    _loading = true;
    notifyListeners();
    _tournaments = await _service.getAllTournaments();
    _loading = false;
    notifyListeners();
  }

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
    final tournament = await _service.createTournament(
      name: name,
      format: format,
      era: era,
      bestOf: bestOf,
      selections: selections,
      doubleRoundRobin: doubleRoundRobin,
      ladderTotalRounds: ladderTotalRounds,
      worldCupGroupCount: worldCupGroupCount,
      worldCupQualifiersPerGroup: worldCupQualifiersPerGroup,
      randomizeSeeding: randomizeSeeding,
    );
    await loadTournaments();
    return tournament;
  }

  Future<List<Participant>> getParticipants(String tournamentId) =>
      _service.getParticipants(tournamentId);

  Future<List<TournamentMatch>> getMatches(String tournamentId) =>
      _service.getMatches(tournamentId);

  Future<void> updateParticipantDeck({
    required Participant participant,
    String? deckId,
  }) async {
    await _service.updateParticipantDeck(
      participant: participant,
      deckId: deckId,
    );
    notifyListeners();
  }

  Future<List<StandingEntry>> getStandings(Tournament tournament) =>
      _service.getStandings(tournament);

  Future<void> dropParticipant({
    required Tournament tournament,
    required Participant participant,
  }) async {
    await _service.dropParticipant(
      tournament: tournament,
      participant: participant,
    );
    notifyListeners();
  }

  Future<void> reportResult({
    required Tournament tournament,
    required TournamentMatch match,
    required int gamesA,
    required int gamesB,
    bool isDraw = false,
  }) async {
    await _service.reportResult(
      tournament: tournament,
      match: match,
      gamesA: gamesA,
      gamesB: gamesB,
      isDraw: isDraw,
    );
    notifyListeners();
  }

  Future<void> pauseTournament(Tournament t) async {
    await _service.pauseTournament(t);
    await loadTournaments();
  }

  Future<void> resumeTournament(Tournament t) async {
    await _service.resumeTournament(t);
    await loadTournaments();
  }

  Future<void> closeTournament(Tournament t) async {
    await _service.closeTournament(t);
    await loadTournaments();
  }

  Future<void> deleteTournament(String id) async {
    await _service.deleteTournament(id);
    await loadTournaments();
  }

  TournamentFormat pickRandomFormat() => _service.pickRandomFormat();
  Era pickRandomEra() => _service.pickRandomEra();
}
