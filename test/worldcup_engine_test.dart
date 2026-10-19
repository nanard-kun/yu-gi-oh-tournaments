import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';
import 'package:yugioh_tournaments/models/enums.dart';
import 'package:yugioh_tournaments/models/participant.dart';
import 'package:yugioh_tournaments/models/tournament.dart';
import 'package:yugioh_tournaments/models/tournament_match.dart';
import 'package:yugioh_tournaments/services/tournament_engine/worldcup_engine.dart';

void main() {
  final uuid = Uuid();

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

  List<TournamentMatch> makeGroupMatches({
    required Tournament tournament,
    required List<Participant> participants,
    required int groupCount,
  }) {
    final matches = <TournamentMatch>[];
    int pos = 0;
    for (int g = 1; g <= groupCount; g++) {
      final groupPlayers = participants.where((p) => p.groupNumber == g).toList()
        ..sort((a, b) => (a.seed ?? 0).compareTo(b.seed ?? 0));
      for (int i = 0; i < groupPlayers.length; i++) {
        for (int j = i + 1; j < groupPlayers.length; j++) {
          // Plus petit seed gagne pour établir un classement clair.
          matches.add(TournamentMatch(
            id: uuid.v4(),
            tournamentId: tournament.id,
            roundNumber: 1,
            stageLabel: 'Poule $g',
            bracketSlot: BracketSlot.group,
            groupNumber: g,
            position: pos++,
            participantAId: groupPlayers[i].id,
            participantBId: groupPlayers[j].id,
            bestOf: tournament.bestOf,
            status: MatchStatus.completed,
            winnerParticipantId: groupPlayers[i].id,
            gamesWonA: 2,
            gamesWonB: 0,
          ));
        }
      }
    }
    return matches;
  }

  List<Set<String?>> round1Pairs(List<TournamentMatch> matches) {
    final round1 = matches
        .where((m) => m.bracketSlot == BracketSlot.mainBracket && m.roundNumber == 2)
        .toList();
    if (round1.isEmpty) {
      // Certains cas n'ont pas de décalage de round.
      return matches
          .where((m) => m.bracketSlot == BracketSlot.mainBracket && m.roundNumber == 1)
          .map((m) => {m.participantAId, m.participantBId})
          .toList();
    }
    return round1.map((m) => {m.participantAId, m.participantBId}).toList();
  }

  group('WorldCupEngine', () {
    test('8 joueurs : supporte Top 4 et Top 8 avec pairings croisés attendus', () {
      final t = Tournament(
        id: 'wc8',
        name: 'WC8',
        format: TournamentFormat.worldCup,
        era: Era.moderne,
        bestOf: BestOf.bo3,
        worldCupGroupCount: 2,
      );
      final participants = makeParticipants(t.id, 8);
      final engine = WorldCupEngine();
      engine.generateInitialMatches(t, participants); // assigne groupNumber
      final groupMatches = makeGroupMatches(tournament: t, participants: participants, groupCount: 2);

      final byGroup = {
        1: participants.where((p) => p.groupNumber == 1).toList()..sort((a, b) => (a.seed ?? 0).compareTo(b.seed ?? 0)),
        2: participants.where((p) => p.groupNumber == 2).toList()..sort((a, b) => (a.seed ?? 0).compareTo(b.seed ?? 0)),
      };

      t.worldCupQualifiersPerGroup = 2; // Top 4
      final top4 = engine.startFinalPhase(t, participants, groupMatches).matchesToCreate;
      final top4Pairs = round1Pairs(top4);
      bool hasPair(List<Set<String?>> pairs, String a, String b) =>
          pairs.any((s) => s.length == 2 && s.contains(a) && s.contains(b));
      expect(hasPair(top4Pairs, byGroup[1]![0].id, byGroup[2]![1].id), true); // A1 vs B2
      expect(hasPair(top4Pairs, byGroup[1]![1].id, byGroup[2]![0].id), true); // A2 vs B1

      t.worldCupQualifiersPerGroup = 4; // Top 8
      final top8 = engine.startFinalPhase(t, participants, groupMatches).matchesToCreate;
      final top8Pairs = round1Pairs(top8);
      expect(hasPair(top8Pairs, byGroup[1]![0].id, byGroup[2]![3].id), true); // A1 vs B4
      expect(hasPair(top8Pairs, byGroup[1]![2].id, byGroup[2]![1].id), true); // A3 vs B2
      expect(hasPair(top8Pairs, byGroup[1]![1].id, byGroup[2]![2].id), true); // A2 vs B3
      expect(hasPair(top8Pairs, byGroup[1]![3].id, byGroup[2]![0].id), true); // A4 vs B1
    });

    test('16 joueurs : supporte Top 4 et Top 8 avec pairings croisés', () {
      final t = Tournament(
        id: 'wc16',
        name: 'WC16',
        format: TournamentFormat.worldCup,
        era: Era.moderne,
        bestOf: BestOf.bo3,
        worldCupGroupCount: 4,
      );
      final participants = makeParticipants(t.id, 16);
      final engine = WorldCupEngine();
      engine.generateInitialMatches(t, participants); // assigne groupNumber
      final groupMatches = makeGroupMatches(tournament: t, participants: participants, groupCount: 4);

      final byGroup = {
        for (int g = 1; g <= 4; g++)
          g: participants.where((p) => p.groupNumber == g).toList()
            ..sort((a, b) => (a.seed ?? 0).compareTo(b.seed ?? 0)),
      };

      t.worldCupQualifiersPerGroup = 1; // Top 4
      final top4 = engine.startFinalPhase(t, participants, groupMatches).matchesToCreate;
      final top4Pairs = round1Pairs(top4);
      bool hasPair(List<Set<String?>> pairs, String a, String b) =>
          pairs.any((s) => s.length == 2 && s.contains(a) && s.contains(b));
      expect(hasPair(top4Pairs, byGroup[1]![0].id, byGroup[4]![0].id), true); // A1 vs D1
      expect(hasPair(top4Pairs, byGroup[2]![0].id, byGroup[3]![0].id), true); // B1 vs C1

      t.worldCupQualifiersPerGroup = 2; // Top 8
      final top8 = engine.startFinalPhase(t, participants, groupMatches).matchesToCreate;
      final top8Pairs = round1Pairs(top8);
      expect(hasPair(top8Pairs, byGroup[1]![0].id, byGroup[4]![1].id), true); // A1 vs D2
      expect(hasPair(top8Pairs, byGroup[3]![0].id, byGroup[2]![1].id), true); // C1 vs B2
      expect(hasPair(top8Pairs, byGroup[2]![0].id, byGroup[3]![1].id), true); // B1 vs C2
      expect(hasPair(top8Pairs, byGroup[4]![0].id, byGroup[1]![1].id), true); // D1 vs A2
    });
  });
}
