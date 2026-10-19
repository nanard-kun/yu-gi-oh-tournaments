import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';
import 'package:yugioh_tournaments/models/enums.dart';
import 'package:yugioh_tournaments/models/participant.dart';
import 'package:yugioh_tournaments/models/tournament.dart';
import 'package:yugioh_tournaments/models/tournament_match.dart';
import 'package:yugioh_tournaments/services/tournament_engine/bracket_engine.dart';
import 'package:yugioh_tournaments/services/tournament_engine/swiss_engine.dart';

void main() {
  final uuid = Uuid();

  List<Participant> makeParticipants(String tournamentId, int count) {
    return List.generate(
      count,
      (i) => Participant(id: uuid.v4(), tournamentId: tournamentId, playerId: 'player_$i', seed: i + 1),
    );
  }

  group('BracketEngine (double élimination)', () {
    test('vainqueur main bracket gagne du premier coup en grand final -> tournoi terminé sans reset', () {
      final t = Tournament(id: 'b1', name: 'Bracket', format: TournamentFormat.bracket, era: Era.moderne, bestOf: BestOf.bo3);
      final participants = makeParticipants(t.id, 4);
      final engine = BracketEngine();
      final matches = engine.generateInitialMatches(t, participants);

      // WB Round1 : seed1 vs seed4, seed2 vs seed3.
      final wbR1 = matches.where((m) => m.bracketSlot == BracketSlot.mainBracket && m.roundNumber == 1).toList();
      expect(wbR1.length, 2);

      // seed1 gagne, seed2 gagne -> WB final seed1 vs seed2. Perdants (seed4, seed3) vont en LB.
      engine.reportResult(tournament: t, participants: participants, allMatches: matches, match: wbR1[0], gamesA: 2, gamesB: 0);
      engine.reportResult(tournament: t, participants: participants, allMatches: matches, match: wbR1[1], gamesA: 2, gamesB: 0);

      final wbFinal = matches.firstWhere((m) => m.bracketSlot == BracketSlot.mainBracket && m.roundNumber == 2);
      expect({wbFinal.participantAId, wbFinal.participantBId}, {participants[0].id, participants[1].id});

      engine.reportResult(tournament: t, participants: participants, allMatches: matches, match: wbFinal, gamesA: 2, gamesB: 0);

      final grandFinal = matches.firstWhere((m) => m.bracketSlot == BracketSlot.grandFinal);
      expect(grandFinal.participantAId, isNotNull); // WB champion en slot A

      // Simuler que le champion WB (slot A) gagne la grand final du premier coup.
      final winnerIsA = grandFinal.participantAId == wbFinal.winnerParticipantId;
      expect(winnerIsA, true);

      engine.reportResult(
        tournament: t,
        participants: participants,
        allMatches: matches,
        match: grandFinal,
        gamesA: 2,
        gamesB: 0,
      );
      expect(engine.isTournamentComplete(t, matches), true);
    });

    test('looser bracket final gagne 2 fois (reset) pour remporter le tournoi', () {
      final t = Tournament(id: 'b2', name: 'Bracket', format: TournamentFormat.bracket, era: Era.moderne, bestOf: BestOf.bo3);
      final participants = makeParticipants(t.id, 4);
      final engine = BracketEngine();
      final matches = engine.generateInitialMatches(t, participants);

      final wbR1 = matches.where((m) => m.bracketSlot == BracketSlot.mainBracket && m.roundNumber == 1).toList();
      engine.reportResult(tournament: t, participants: participants, allMatches: matches, match: wbR1[0], gamesA: 2, gamesB: 0);
      engine.reportResult(tournament: t, participants: participants, allMatches: matches, match: wbR1[1], gamesA: 2, gamesB: 0);

      final wbFinal = matches.firstWhere((m) => m.bracketSlot == BracketSlot.mainBracket && m.roundNumber == 2);
      engine.reportResult(tournament: t, participants: participants, allMatches: matches, match: wbFinal, gamesA: 2, gamesB: 0);

      // Looser bracket final : perdants de wbR1 s'affrontent en round1 LB, puis la finale LB
      // (celle reliée à la Grand Final) doit être jouée.
      final lbRound1 = matches.firstWhere((m) => m.bracketSlot == BracketSlot.looserBracket && m.roundNumber == 1);
      engine.reportResult(tournament: t, participants: participants, allMatches: matches, match: lbRound1, gamesA: 2, gamesB: 0);

      final lbFinal = matches.firstWhere((m) => m.bracketSlot == BracketSlot.looserBracket && m.nextMatchId != null && matches.firstWhere((x) => x.id == m.nextMatchId).bracketSlot == BracketSlot.grandFinal);
      engine.reportResult(tournament: t, participants: participants, allMatches: matches, match: lbFinal, gamesA: 2, gamesB: 0);

      final grandFinal = matches.firstWhere((m) => m.bracketSlot == BracketSlot.grandFinal);
      expect(grandFinal.participantBId, lbFinal.winnerParticipantId);

      // Le finaliste du looser bracket gagne la grand final -> reset nécessaire.
      engine.reportResult(
        tournament: t,
        participants: participants,
        allMatches: matches,
        match: grandFinal,
        gamesA: 0,
        gamesB: 2,
      );
      expect(engine.isTournamentComplete(t, matches), false);

      final reset = matches.firstWhere((m) => m.bracketSlot == BracketSlot.grandFinalReset);
      expect(reset.participantAId, isNotNull);
      expect(reset.participantBId, isNotNull);

      engine.reportResult(tournament: t, participants: participants, allMatches: matches, match: reset, gamesA: 1, gamesB: 2);
      expect(engine.isTournamentComplete(t, matches), true);
    });

    test('scénario complet 8 joueurs (pairing seedé 1v8,3v6,2v7,4v5 + looser bracket + reset)', () {
      final t = Tournament(id: 'b8', name: 'Bracket8', format: TournamentFormat.bracket, era: Era.moderne, bestOf: BestOf.bo3);
      final participants = makeParticipants(t.id, 8);
      final engine = BracketEngine();
      final matches = engine.generateInitialMatches(t, participants);
      final idFor = {for (int i = 0; i < 8; i++) i + 1: participants[i].id}; // seed -> id

      void win(TournamentMatch m, bool aWins) {
        engine.reportResult(
            tournament: t, participants: participants, allMatches: matches, match: m, gamesA: aWins ? 2 : 0, gamesB: aWins ? 0 : 2);
      }

      List<TournamentMatch> roundOf(BracketSlot slot, int round) =>
          matches.where((m) => m.bracketSlot == slot && m.roundNumber == round).toList()
            ..sort((a, b) => a.position.compareTo(b.position));

      // Round 1 main bracket : appariement seedé façon bracket compétitif 1v8, 3v6, 2v7, 4v5.
      final r1 = roundOf(BracketSlot.mainBracket, 1);
      expect(r1.map((m) => {m.participantAId, m.participantBId}).toList(), [
        {idFor[1], idFor[8]},
        {idFor[3], idFor[6]},
        {idFor[2], idFor[7]},
        {idFor[4], idFor[5]},
      ]);
      win(r1[0], true); // seed1 bat seed8
      win(r1[1], true); // seed3 bat seed6
      win(r1[2], true); // seed2 bat seed7
      win(r1[3], false); // seed5 bat seed4

      // Looser bracket round1 : perdants R1 adjacents -> seed8 vs seed6, seed7 vs seed4.
      final lb1 = roundOf(BracketSlot.looserBracket, 1);
      expect(lb1.map((m) => {m.participantAId, m.participantBId}).toList(), [
        {idFor[8], idFor[6]},
        {idFor[7], idFor[4]},
      ]);
      win(lb1[0], true); // seed8 bat seed6
      win(lb1[1], false); // seed4 bat seed7

      // Main bracket round2 : seed1 vs seed3, seed2 vs seed5.
      final r2 = roundOf(BracketSlot.mainBracket, 2);
      expect(r2.map((m) => {m.participantAId, m.participantBId}).toList(), [
        {idFor[1], idFor[3]},
        {idFor[2], idFor[5]},
      ]);
      win(r2[0], true); // seed1 bat seed3
      win(r2[1], false); // seed5 bat seed2

      // Looser bracket round2 (drop-in) : seed8 vs seed3, seed4 vs seed2.
      final lb2 = roundOf(BracketSlot.looserBracket, 2);
      expect(lb2.map((m) => {m.participantAId, m.participantBId}).toList(), [
        {idFor[8], idFor[3]},
        {idFor[4], idFor[2]},
      ]);
      win(lb2[0], true); // seed8 bat seed3
      win(lb2[1], false); // seed2 bat seed4

      // Main bracket round3 (finale) : seed1 vs seed5.
      final r3 = matches.firstWhere((m) => m.bracketSlot == BracketSlot.mainBracket && m.roundNumber == 3);
      expect({r3.participantAId, r3.participantBId}, {idFor[1], idFor[5]});
      win(r3, true); // seed1 bat seed5

      // Looser bracket round3 : seed8 vs seed2.
      final lb3 = matches.firstWhere((m) => m.bracketSlot == BracketSlot.looserBracket && m.roundNumber == 3);
      expect({lb3.participantAId, lb3.participantBId}, {idFor[8], idFor[2]});
      win(lb3, false); // seed2 bat seed8

      // Looser bracket round4 (finale LB) : seed2 vs seed5.
      final lb4 = matches.firstWhere((m) => m.bracketSlot == BracketSlot.looserBracket && m.roundNumber == 4);
      expect({lb4.participantAId, lb4.participantBId}, {idFor[2], idFor[5]});
      win(lb4, false); // seed5 bat seed2

      // Grande finale : seed1 (champion main bracket) vs seed5 (champion looser bracket).
      final grandFinal = matches.firstWhere((m) => m.bracketSlot == BracketSlot.grandFinal);
      expect(grandFinal.participantAId, idFor[1]);
      expect(grandFinal.participantBId, idFor[5]);
      win(grandFinal, false); // seed5 gagne -> reset
      expect(engine.isTournamentComplete(t, matches), false);

      final reset = matches.firstWhere((m) => m.bracketSlot == BracketSlot.grandFinalReset);
      expect(reset.participantAId, idFor[1]);
      expect(reset.participantBId, idFor[5]);
      win(reset, true); // seed1 gagne le reset -> champion du tournoi
      expect(engine.isTournamentComplete(t, matches), true);

      final standings = engine.computeStandings(t, participants, matches);
      expect(standings.first.participantId, idFor[1]);
    });

    test('7 joueurs : le slot looser bracket impossible devient un bye, pas un blocage', () {
      final t = Tournament(
        id: 'b7',
        name: 'Bracket7',
        format: TournamentFormat.bracket,
        era: Era.moderne,
        bestOf: BestOf.bo3,
      );
      final participants = makeParticipants(t.id, 7);
      final engine = BracketEngine();
      final matches = engine.generateInitialMatches(t, participants);
      final idFor = {for (int i = 0; i < 7; i++) i + 1: participants[i].id};

      List<TournamentMatch> roundOf(BracketSlot slot, int round) =>
          matches.where((m) => m.bracketSlot == slot && m.roundNumber == round).toList()
            ..sort((a, b) => a.position.compareTo(b.position));

      void win(TournamentMatch m, bool aWins) {
        engine.reportResult(
          tournament: t,
          participants: participants,
          allMatches: matches,
          match: m,
          gamesA: aWins ? 2 : 0,
          gamesB: aWins ? 0 : 2,
        );
      }

      final wb1 = roundOf(BracketSlot.mainBracket, 1);
      // Match 0 = seed1 vs seed8 (absent) est auto-bye dès l'init.
      expect(wb1[0].status, MatchStatus.completed);
      expect(wb1[0].winnerParticipantId, idFor[1]);

      final lb1 = roundOf(BracketSlot.looserBracket, 1);
      expect(lb1[0].status, MatchStatus.pending);

      // Tant que la source opposée est encore jouable, pas de bye anticipé.
      win(wb1[2], true); // seed2 bat seed7
      expect(lb1[1].status, MatchStatus.pending);

      // Une fois seed3 vs seed6 terminé, le slot opposé de lb1[0] est impossible
      // (provenait d'un bye WB), donc auto-bye pour seed6.
      win(wb1[1], true); // seed3 bat seed6 => seed6 descend en LB
      expect(lb1[0].status, MatchStatus.completed);
      expect(lb1[0].winnerParticipantId, idFor[6]);
    });

    test('5 joueurs : round 2 looser bracket auto-bye si branche opposée impossible', () {
      final t = Tournament(
        id: 'b5',
        name: 'Bracket5',
        format: TournamentFormat.bracket,
        era: Era.moderne,
        bestOf: BestOf.bo3,
      );
      final participants = makeParticipants(t.id, 5);
      final engine = BracketEngine();
      final matches = engine.generateInitialMatches(t, participants);

      List<TournamentMatch> roundOf(BracketSlot slot, int round) =>
          matches.where((m) => m.bracketSlot == slot && m.roundNumber == round).toList()
            ..sort((a, b) => a.position.compareTo(b.position));

      void win(TournamentMatch m, bool aWins) {
        engine.reportResult(
          tournament: t,
          participants: participants,
          allMatches: matches,
          match: m,
          gamesA: aWins ? 2 : 0,
          gamesB: aWins ? 0 : 2,
        );
      }

      final wb1 = roundOf(BracketSlot.mainBracket, 1);
      // Seul match réel du round 1 : position 3.
      win(wb1[3], true);

      final wb2 = roundOf(BracketSlot.mainBracket, 2);
      win(wb2[0], true);
      win(wb2[1], true);

      final lb2 = roundOf(BracketSlot.looserBracket, 2);

      // Aucune rencontre LB2 ne doit rester bloquée avec un seul joueur en attente impossible.
      final blockedOneSided = lb2.where((m) =>
          m.status == MatchStatus.pending &&
          ((m.participantAId != null && m.participantBId == null) ||
              (m.participantAId == null && m.participantBId != null)));
      expect(blockedOneSided.isEmpty, true);

      // On attend exactement un bye auto en LB2 (score 2-0 ou 0-2 selon slot).
      final autoByes = lb2.where((m) =>
          m.status == MatchStatus.completed &&
          m.winnerParticipantId != null &&
          ((m.participantAId != null && m.participantBId == null) ||
              (m.participantAId == null && m.participantBId != null)));
      expect(autoByes.length, 1);
      final bye = autoByes.first;
      expect(bye.gamesWonA + bye.gamesWonB, 2);
    });
  });

  group('SwissEngine', () {
    test('round 1 : pairing par seed (moitié haute vs moitié basse via score group)', () {
      final t = Tournament(id: 's1', name: 'Swiss', format: TournamentFormat.swiss, era: Era.moderne, bestOf: BestOf.bo3);
      final participants = makeParticipants(t.id, 8);
      final engine = SwissEngine();
      final round1 = engine.generateInitialMatches(t, participants);
      expect(round1.length, 4);
    });

    test('arrête la phase suisse quand <=1 joueur invaincu, puis transition vers le top', () {
      final t = Tournament(id: 's2', name: 'Swiss', format: TournamentFormat.swiss, era: Era.moderne, bestOf: BestOf.bo3);
      final participants = makeParticipants(t.id, 4);
      final engine = SwissEngine();
      var round1 = engine.generateInitialMatches(t, participants);

      // 2 matchs, faisons gagner seed1 et seed3 (2 invaincus restants après round1).
      for (final m in round1) {
        engine.reportResult(tournament: t, participants: participants, allMatches: round1, match: m, gamesA: 2, gamesB: 0);
      }
      expect(engine.shouldEndSwissPhase(participants, round1), false); // 2 joueurs à 0 défaite

      final round2 = engine.generateNextSwissRound(t, participants, round1, 2);
      expect(round2.length, 2);

      // Round2 : les 2 invaincus (gagnants round1) doivent s'affronter (même score, pas déjà joués).
      final winnersRound1 = round1.map((m) => m.winnerParticipantId).toSet();
      final matchBetweenWinners = round2.firstWhere(
        (m) => winnersRound1.contains(m.participantAId) && winnersRound1.contains(m.participantBId),
        orElse: () => round2.first,
      );
      expect(winnersRound1.contains(matchBetweenWinners.participantAId), true);

      for (final m in round2) {
        engine.reportResult(tournament: t, participants: participants, allMatches: round2, match: m, gamesA: 2, gamesB: 0);
      }
      final allMatches = [...round1, ...round2];
      expect(engine.shouldEndSwissPhase(participants, allMatches), true); // 1 seul invaincu restant

      final result = engine.startTopPhase(t, participants, allMatches);
      expect(result.matchesToCreate.isNotEmpty, true);
      expect(t.swissTopStarted, true);
    });

    test('7 joueurs : round 2 garde les pairings par score (J6 vs J7)', () {
      final t = Tournament(id: 's7p', name: 'Swiss7', format: TournamentFormat.swiss, era: Era.moderne, bestOf: BestOf.bo3);
      final participants = makeParticipants(t.id, 7);
      final engine = SwissEngine();
      final round1 = engine.generateInitialMatches(t, participants);
      final idFor = {for (int i = 0; i < 7; i++) i + 1: participants[i].id};

      TournamentMatch findRound1(int seedA, int seedB) => round1.firstWhere((m) =>
          (m.participantAId == idFor[seedA] && m.participantBId == idFor[seedB]) ||
          (m.participantAId == idFor[seedB] && m.participantBId == idFor[seedA]));

      void winBySeed(TournamentMatch m, int winnerSeed) {
        final aWins = m.participantAId == idFor[winnerSeed];
        engine.reportResult(
          tournament: t,
          participants: participants,
          allMatches: round1,
          match: m,
          gamesA: aWins ? 2 : 0,
          gamesB: aWins ? 0 : 2,
        );
      }

      winBySeed(findRound1(1, 2), 1);
      winBySeed(findRound1(3, 4), 3);
      winBySeed(findRound1(5, 6), 6);

      final round2 = engine.generateNextSwissRound(t, participants, round1, 2);
      final pairSets = round2
          .where((m) => m.participantBId != null)
          .map((m) => {m.participantAId, m.participantBId})
          .toList();

      bool hasPair(String? a, String? b) =>
          pairSets.any((s) => s.length == 2 && s.contains(a) && s.contains(b));
      expect(hasPair(idFor[1], idFor[3]), true);
      expect(hasPair(idFor[6], idFor[7]), true);

      // Le dernier match joué doit rester dans le groupe à 0 point.
      final lowGroupMatch = pairSets.firstWhere(
        (s) => !s.contains(idFor[1]) && !s.contains(idFor[3]) && !s.contains(idFor[6]) && !s.contains(idFor[7]),
      );
      expect(
        lowGroupMatch.every((id) => id == idFor[2] || id == idFor[4] || id == idFor[5]),
        true,
      );

      final standingsAfterR1 = engine.computeStandings(t, participants, round1);
      final s7 = standingsAfterR1.firstWhere((s) => s.participantId == idFor[7]);
      expect(s7.points, 3); // victoire par exempt correctement comptée
      expect((s7.note?.isNotEmpty ?? false), true); // indicateur de départage disponible
    });

    test('7 joueurs : classement départagé par force des adversaires (buchholz)', () {
      final t = Tournament(id: 's7r', name: 'Swiss7Rank', format: TournamentFormat.swiss, era: Era.moderne, bestOf: BestOf.bo3);
      final participants = makeParticipants(t.id, 7);
      final engine = SwissEngine();
      final allMatches = <TournamentMatch>[];
      final idFor = {for (int i = 0; i < 7; i++) i + 1: participants[i].id};

      TournamentMatch findMatch(List<TournamentMatch> round, int seedA, int seedB) => round.firstWhere((m) =>
          (m.participantAId == idFor[seedA] && m.participantBId == idFor[seedB]) ||
          (m.participantAId == idFor[seedB] && m.participantBId == idFor[seedA]));

      void winSeed(
        List<TournamentMatch> round,
        int seedA,
        int seedB,
        int winnerSeed,
      ) {
        final m = findMatch(round, seedA, seedB);
        final aWins = m.participantAId == idFor[winnerSeed];
        engine.reportResult(
          tournament: t,
          participants: participants,
          allMatches: allMatches,
          match: m,
          gamesA: aWins ? 2 : 0,
          gamesB: aWins ? 0 : 2,
        );
      }

      // Round 1
      final r1 = engine.generateInitialMatches(t, participants);
      allMatches.addAll(r1);
      winSeed(r1, 1, 2, 1);
      winSeed(r1, 3, 4, 3);
      winSeed(r1, 5, 6, 6);

      // Round 2
      final r2 = engine.generateNextSwissRound(t, participants, allMatches, 2);
      allMatches.addAll(r2);
      winSeed(r2, 1, 3, 1);
      winSeed(r2, 6, 7, 7);
      winSeed(r2, 2, 4, 4);

      // Round 3
      final r3 = engine.generateNextSwissRound(t, participants, allMatches, 3);
      allMatches.addAll(r3);
      winSeed(r3, 1, 7, 7);
      winSeed(r3, 3, 6, 3);
      winSeed(r3, 4, 5, 5);

      final standings = engine.computeStandings(t, participants, allMatches);
      final rankedIds = standings.map((s) => s.participantId).toList();
      expect(rankedIds, [
        idFor[7], // 9 pts
        idFor[1], // 6 pts + meilleur parcours
        idFor[3], // 6 pts
        idFor[5], // 6 pts (avec un exempt)
        idFor[6], // 3 pts + meilleurs adversaires
        idFor[4], // 3 pts
        idFor[2], // 3 pts (victoire via exempt)
      ]);
    });
  });
}
