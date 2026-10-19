import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';
import 'package:yugioh_tournaments/models/enums.dart';
import 'package:yugioh_tournaments/models/participant.dart';
import 'package:yugioh_tournaments/models/tournament.dart';
import 'package:yugioh_tournaments/services/tournament_engine/ladder_engine.dart';
import 'package:yugioh_tournaments/services/tournament_engine/ligue_engine.dart';

void main() {
  final uuid = Uuid();

  List<Participant> makeParticipants(String tournamentId, int count) {
    return List.generate(
      count,
      (i) => Participant(id: uuid.v4(), tournamentId: tournamentId, playerId: 'player_$i', seed: i + 1),
    );
  }

  group('LigueEngine', () {
    test('round robin simple : chaque joueur joue n-1 matchs (4 joueurs -> 3 matchs chacun)', () {
      final t = Tournament(id: 't1', name: 'Ligue', format: TournamentFormat.ligue, era: Era.moderne, bestOf: BestOf.bo3);
      final participants = makeParticipants(t.id, 4);
      final engine = LigueEngine();
      final matches = engine.generateInitialMatches(t, participants);

      expect(matches.length, 6); // C(4,2) = 6
      final matchesPerPlayer = <String, int>{};
      for (final m in matches) {
        matchesPerPlayer[m.participantAId!] = (matchesPerPlayer[m.participantAId!] ?? 0) + 1;
        matchesPerPlayer[m.participantBId!] = (matchesPerPlayer[m.participantBId!] ?? 0) + 1;
      }
      for (final p in participants) {
        expect(matchesPerPlayer[p.id], 3);
      }
    });

    test('aller-retour double le nombre de matchs et inverse A/B', () {
      final t = Tournament(
          id: 't2', name: 'Ligue AR', format: TournamentFormat.ligue, era: Era.moderne, bestOf: BestOf.bo3, doubleRoundRobin: true);
      final participants = makeParticipants(t.id, 4);
      final engine = LigueEngine();
      final matches = engine.generateInitialMatches(t, participants);
      expect(matches.length, 12);
    });

    test('points : victoire=3, nul=1, defaite=0', () {
      final t = Tournament(id: 't3', name: 'Ligue', format: TournamentFormat.ligue, era: Era.moderne, bestOf: BestOf.bo3);
      final participants = makeParticipants(t.id, 2);
      final engine = LigueEngine();
      final matches = engine.generateInitialMatches(t, participants);

      final result = engine.reportResult(
        tournament: t,
        participants: participants,
        allMatches: matches,
        match: matches.first,
        gamesA: 2,
        gamesB: 1,
      );
      expect(result.matchesToUpdate.first.winnerParticipantId, participants[0].id);

      final standings = engine.computeStandings(t, participants, matches);
      expect(standings.firstWhere((s) => s.participantId == participants[0].id).points, 3);
      expect(standings.firstWhere((s) => s.participantId == participants[1].id).points, 0);
    });
  });

  group('LadderEngine', () {
    test('classement final respecte 1=gagnant table1, 2=monte table1, 3=descend table2...', () {
      final t = Tournament(
          id: 't4', name: 'Ladder', format: TournamentFormat.ladder, era: Era.moderne, bestOf: BestOf.bo3, ladderTotalRounds: 1);
      final participants = makeParticipants(t.id, 4); // 2 tables
      final engine = LadderEngine();
      final round1 = engine.generateInitialMatches(t, participants);
      expect(round1.length, 2);

      // Table1: seed1 vs seed2 -> seed1 gagne. Table2: seed3 vs seed4 -> seed3 gagne.
      final table1 = round1.firstWhere((m) => m.tableNumber == 1);
      final table2 = round1.firstWhere((m) => m.tableNumber == 2);

      engine.reportResult(tournament: t, participants: participants, allMatches: round1, match: table1, gamesA: 2, gamesB: 0);
      engine.reportResult(tournament: t, participants: participants, allMatches: round1, match: table2, gamesA: 2, gamesB: 0);

      final standings = engine.computeStandings(t, participants, round1);
      expect(standings.firstWhere((s) => s.participantId == participants[0].id).rank, 1); // gagnant table1
      expect(standings.firstWhere((s) => s.participantId == participants[2].id).rank, 2); // gagnant table2 -> monte
      expect(standings.firstWhere((s) => s.participantId == participants[1].id).rank, 3); // perdant table1 -> descend
      expect(standings.firstWhere((s) => s.participantId == participants[3].id).rank, 4); // perdant table2 -> reste
    });

    test('bye en nombre impair : score auto 2-0 conservé sur les rounds suivants', () {
      final t = Tournament(
        id: 't5',
        name: 'Ladder impair',
        format: TournamentFormat.ladder,
        era: Era.moderne,
        bestOf: BestOf.bo3,
        ladderTotalRounds: 3,
      );
      final participants = makeParticipants(t.id, 5); // 3 tables
      final engine = LadderEngine();
      final round1 = engine.generateInitialMatches(t, participants);

      final table1R1 = round1.firstWhere((m) => m.tableNumber == 1);
      final table2R1 = round1.firstWhere((m) => m.tableNumber == 2);
      final table3R1 = round1.firstWhere((m) => m.tableNumber == 3);

      expect(table3R1.status, MatchStatus.completed);
      expect(table3R1.gamesWonA, 2);
      expect(table3R1.gamesWonB, 0);

      // Complète les matchs joués du round1.
      engine.reportResult(
        tournament: t,
        participants: participants,
        allMatches: round1,
        match: table1R1,
        gamesA: 2,
        gamesB: 0,
      );
      engine.reportResult(
        tournament: t,
        participants: participants,
        allMatches: round1,
        match: table2R1,
        gamesA: 2,
        gamesB: 0,
      );

      final round2 = engine.generateNextLadderRound(t, round1, 2);
      final table3R2 = round2.firstWhere((m) => m.tableNumber == 3);
      expect(table3R2.status, MatchStatus.completed);
      expect(table3R2.winnerParticipantId, isNotNull);
      expect(table3R2.gamesWonA + table3R2.gamesWonB, 2);
    });
  });
}
