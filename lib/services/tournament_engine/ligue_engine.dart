import 'package:uuid/uuid.dart';

import '../../models/enums.dart';
import '../../models/participant.dart';
import '../../models/standing_entry.dart';
import '../../models/tournament.dart';
import '../../models/tournament_match.dart';
import 'engine_result.dart';
import 'tournament_engine.dart';

/// Format "Ligue" : tout le monde rencontre tout le monde (méthode du cercle),
/// avec option aller/retour. Toutes les rencontres sont générées dès le départ.
class LigueEngine implements TournamentEngine {
  final Uuid _uuid = const Uuid();

  @override
  List<TournamentMatch> generateInitialMatches(
    Tournament tournament,
    List<Participant> participants,
  ) {
    final List<Participant> players = List.of(participants);
    final bool hasBye = players.length.isOdd;
    if (hasBye) {
      players.add(
        Participant(
          id: '__bye__',
          tournamentId: tournament.id,
          playerId: '__bye__',
        ),
      );
    }

    final int n = players.length;
    final int roundsPerLeg = n - 1;
    final List<TournamentMatch> matches = [];

    // Méthode du cercle : le premier joueur est fixe, les autres tournent.
    final List<Participant> rotating = players.sublist(1);

    int position = 0;
    for (int round = 0; round < roundsPerLeg; round++) {
      final List<Participant> roundOrder = [players[0], ...rotating];
      final int half = n ~/ 2;
      for (int i = 0; i < half; i++) {
        final Participant p1 = roundOrder[i];
        final Participant p2 = roundOrder[n - 1 - i];
        if (p1.id == '__bye__' || p2.id == '__bye__')
          continue; // bye = pas de match ce round-là

        matches.add(
          TournamentMatch(
            id: _uuid.v4(),
            tournamentId: tournament.id,
            roundNumber: round + 1,
            stageLabel: 'Journée ${round + 1}',
            bracketSlot: BracketSlot.group,
            position: position++,
            participantAId: p1.id,
            participantBId: p2.id,
            bestOf: tournament.bestOf,
          ),
        );
      }
      // Rotation : on déplace le dernier élément de `rotating` en tête.
      rotating.insert(0, rotating.removeLast());
    }

    if (tournament.doubleRoundRobin) {
      final int firstLegRounds = roundsPerLeg;
      final List<TournamentMatch> secondLeg = [];
      for (final m in matches) {
        secondLeg.add(
          TournamentMatch(
            id: _uuid.v4(),
            tournamentId: tournament.id,
            roundNumber: m.roundNumber + firstLegRounds,
            stageLabel: 'Journée ${m.roundNumber + firstLegRounds}',
            bracketSlot: BracketSlot.group,
            position: position++,
            // Match retour : les adversaires sont inversés (A/B échangés).
            participantAId: m.participantBId,
            participantBId: m.participantAId,
            bestOf: tournament.bestOf,
          ),
        );
      }
      matches.addAll(secondLeg);
    }

    return matches;
  }

  @override
  EngineUpdateResult reportResult({
    required Tournament tournament,
    required List<Participant> participants,
    required List<TournamentMatch> allMatches,
    required TournamentMatch match,
    required int gamesA,
    required int gamesB,
    bool isDraw = false,
  }) {
    match.gamesWonA = gamesA;
    match.gamesWonB = gamesB;
    match.isDraw = isDraw;
    match.status = MatchStatus.completed;
    match.completedAt = DateTime.now();
    if (isDraw) {
      match.winnerParticipantId = null;
    } else {
      match.winnerParticipantId = gamesA > gamesB
          ? match.participantAId
          : match.participantBId;
    }

    return EngineUpdateResult(matchesToUpdate: [match]);
  }

  @override
  List<StandingEntry> computeStandings(
    Tournament tournament,
    List<Participant> participants,
    List<TournamentMatch> matches,
  ) {
    return EngineCommon.roundRobinStandings(participants, matches);
  }

  @override
  bool isTournamentComplete(
    Tournament tournament,
    List<TournamentMatch> matches,
  ) {
    return matches.every((m) => m.status == MatchStatus.completed);
  }
}
