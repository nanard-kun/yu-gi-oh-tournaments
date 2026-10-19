import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';
import 'package:yugioh_tournaments/models/enums.dart';
import 'package:yugioh_tournaments/models/participant.dart';
import 'package:yugioh_tournaments/models/tournament.dart';
import 'package:yugioh_tournaments/services/tournament_engine/top_engine.dart';

void main() {
  final uuid = Uuid();

  Tournament makeTournament(String id) => Tournament(
        id: id,
        name: 'Test',
        format: TournamentFormat.top,
        era: Era.moderne,
        bestOf: BestOf.bo3,
      );

  List<Participant> makeParticipants(String tournamentId, int count) {
    return List.generate(
      count,
      (i) => Participant(
        id: uuid.v4(),
        tournamentId: tournamentId,
        playerId: 'player_$i',
        seed: i + 1,
      ),
    );
  }

  group('TopEngine', () {
    test('génère le bon nombre de matchs pour un top 4 (1v4, 2v3 + petite finale)', () {
      final t = makeTournament('t1');
      final participants = makeParticipants(t.id, 4);
      final engine = TopEngine();

      final matches = engine.generateInitialMatches(t, participants);

      final round1 = matches.where((m) => m.roundNumber == 1 && m.bracketSlot == BracketSlot.mainBracket).toList();
      expect(round1.length, 2);
      expect(round1[0].participantAId, participants[0].id); // seed 1
      expect(round1[0].participantBId, participants[3].id); // seed 4
      expect(round1[1].participantAId, participants[1].id); // seed 2
      expect(round1[1].participantBId, participants[2].id); // seed 3

      final thirdPlace = matches.where((m) => m.bracketSlot == BracketSlot.thirdPlace);
      expect(thirdPlace.length, 1);
    });

    test('pairing top 8 respecte 1v8,3v6,2v7,4v5', () {
      final t = makeTournament('t2');
      final participants = makeParticipants(t.id, 8);
      final engine = TopEngine();

      final matches = engine.generateInitialMatches(t, participants);
      final round1 = matches.where((m) => m.roundNumber == 1 && m.bracketSlot == BracketSlot.mainBracket).toList();

      expect(round1.length, 4);
      bool hasPair(int seedA, int seedB) => round1.any((m) =>
          (m.participantAId == participants[seedA - 1].id && m.participantBId == participants[seedB - 1].id));
      expect(hasPair(1, 8), true);
      expect(hasPair(3, 6), true);
      expect(hasPair(2, 7), true);
      expect(hasPair(4, 5), true);
    });

    test('propage le vainqueur au round suivant et gère la petite finale (top4)', () {
      final t = makeTournament('t3');
      final participants = makeParticipants(t.id, 4);
      final engine = TopEngine();
      final matches = engine.generateInitialMatches(t, participants);

      final semi1 = matches.firstWhere((m) => m.position == 0 && m.bracketSlot == BracketSlot.mainBracket);
      final semi2 = matches.firstWhere((m) => m.position == 1 && m.bracketSlot == BracketSlot.mainBracket);

      // Seed1 bat Seed4 2-0
      engine.reportResult(
        tournament: t,
        participants: participants,
        allMatches: matches,
        match: semi1,
        gamesA: 2,
        gamesB: 0,
      );
      expect(semi1.winnerParticipantId, participants[0].id);

      // Seed2 bat Seed3 2-1
      engine.reportResult(
        tournament: t,
        participants: participants,
        allMatches: matches,
        match: semi2,
        gamesA: 2,
        gamesB: 1,
      );
      expect(semi2.winnerParticipantId, participants[1].id);

      final finalMatch = matches.firstWhere((m) => m.bracketSlot == BracketSlot.mainBracket && m.nextMatchId == null);
      expect(finalMatch.participantAId, participants[0].id);
      expect(finalMatch.participantBId, participants[1].id);

      final thirdPlace = matches.firstWhere((m) => m.bracketSlot == BracketSlot.thirdPlace);
      expect({thirdPlace.participantAId, thirdPlace.participantBId}, {participants[3].id, participants[2].id});
    });

    test('gère un bye automatique quand effectif non complet (3 joueurs -> top4 avec bye)', () {
      final t = makeTournament('t4');
      final participants = makeParticipants(t.id, 3);
      final engine = TopEngine();
      final matches = engine.generateInitialMatches(t, participants);

      // Seed4 n'existe pas -> bye pour seed1 automatiquement résolu.
      // La finale est désormais décalée d'un round (totalRounds+1) pour laisser sa place
      // à la petite finale (qui occupe le round intermédiaire, ici round 2).
      final round3 = matches.where((m) => m.roundNumber == 3 && m.bracketSlot == BracketSlot.mainBracket).toList();
      expect(round3.length, 1);
      // Le vainqueur du bye (seed1) doit déjà être placé au round de la finale.
      expect(round3.first.participantAId == participants[0].id || round3.first.participantBId == participants[0].id, true);
    });

    test('5 joueurs : pas de victoire automatique prématurée au round 2', () {
      final t = makeTournament('t5');
      final participants = makeParticipants(t.id, 5);
      final engine = TopEngine();
      final matches = engine.generateInitialMatches(t, participants);

      final round1 = matches
          .where((m) => m.roundNumber == 1 && m.bracketSlot == BracketSlot.mainBracket)
          .toList()
        ..sort((a, b) => a.position.compareTo(b.position));

      // Le 4e match du round1 est le seul match réellement joué à 5 joueurs (seed4 vs seed5).
      final playedRound1 = round1[3];
      expect(playedRound1.status, MatchStatus.pending);

      final round2 = matches
          .where((m) => m.roundNumber == 2 && m.bracketSlot == BracketSlot.mainBracket)
          .toList()
        ..sort((a, b) => a.position.compareTo(b.position));

      // Avant le résultat du dernier match du round1, ce match doit attendre son 2e joueur.
      expect(round2[1].status, MatchStatus.pending);
      expect(round2[1].participantAId, isNotNull);
      expect(round2[1].participantBId, isNull);

      engine.reportResult(
        tournament: t,
        participants: participants,
        allMatches: matches,
        match: playedRound1,
        gamesA: 0,
        gamesB: 2,
      );

      // Après résultat : les 2 joueurs sont présents, mais le match n'est pas auto-résolu.
      expect(round2[1].participantAId, isNotNull);
      expect(round2[1].participantBId, isNotNull);
      expect(round2[1].status, MatchStatus.pending);
      expect(round2[1].winnerParticipantId, isNull);
    });
  });
}
