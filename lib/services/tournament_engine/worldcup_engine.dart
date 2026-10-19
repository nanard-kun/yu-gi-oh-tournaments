import 'package:uuid/uuid.dart';

import '../../models/enums.dart';
import '../../models/participant.dart';
import '../../models/standing_entry.dart';
import '../../models/tournament.dart';
import '../../models/tournament_match.dart';
import 'engine_result.dart';
import 'top_engine.dart';
import 'tournament_engine.dart';

/// Format "Poule" (dit "Coupe du monde") : uniquement pour 8 ou 16 joueurs.
/// - 8 joueurs : 2 poules de 4 (format ligue), puis Top 4 ou Top 8 (configurable).
/// - 16 joueurs : 4 poules de 4 (format ligue), puis Top 4 / Top 8 / Top 16 (configurable).
class WorldCupEngine implements TournamentEngine {
  final Uuid _uuid = const Uuid();
  final TopEngine _topEngine = TopEngine();

  /// Nombre de poules (toujours des poules de 4 joueurs) pour un effectif donné.
  /// Seuls 8 et 16 joueurs sont supportés par ce format.
  static int groupCountFor(int participantCount) {
    if (participantCount != 8 && participantCount != 16) {
      throw ArgumentError(
        'Le format Poule ne supporte que 8 ou 16 joueurs (reçu: $participantCount).',
      );
    }
    return participantCount ~/ 4;
  }

  static List<int> supportedTopSizesFor(int participantCount) {
    if (participantCount == 8) return [4, 8];
    if (participantCount == 16) return [4, 8, 16];
    throw ArgumentError(
      'Le format Poule ne supporte que 8 ou 16 joueurs (reçu: $participantCount).',
    );
  }

  static int qualifiersPerGroupForTopSize({
    required int participantCount,
    required int topSize,
  }) {
    final groupCount = groupCountFor(participantCount);
    if (!supportedTopSizesFor(participantCount).contains(topSize)) {
      throw ArgumentError(
        'Top non supporté pour $participantCount joueurs: Top $topSize.',
      );
    }
    return topSize ~/ groupCount;
  }

  @override
  List<TournamentMatch> generateInitialMatches(
    Tournament tournament,
    List<Participant> participants,
  ) {
    final int groupCount = groupCountFor(participants.length);
    final List<List<Participant>> groups = List.generate(groupCount, (_) => []);

    final sorted = List<Participant>.of(participants)
      ..sort((a, b) => (a.seed ?? 0).compareTo(b.seed ?? 0));
    for (int i = 0; i < sorted.length; i++) {
      final g = i % groupCount;
      sorted[i].groupNumber = g + 1;
      groups[g].add(sorted[i]);
    }

    final List<TournamentMatch> matches = [];
    int position = 0;
    for (int g = 0; g < groups.length; g++) {
      final groupPlayers = groups[g];
      // Round robin simple à l'intérieur de la poule (méthode du cercle).
      final List<Participant> players = List.of(groupPlayers);
      final bool hasBye = players.length.isOdd;
      if (hasBye) {
        players.add(
          Participant(
            id: '__bye_g${g}__',
            tournamentId: tournament.id,
            playerId: '__bye__',
          ),
        );
      }
      final int n = players.length;
      final int rounds = n - 1;
      final rotating = players.sublist(1);
      for (int round = 0; round < rounds; round++) {
        final roundOrder = [players[0], ...rotating];
        final half = n ~/ 2;
        for (int i = 0; i < half; i++) {
          final p1 = roundOrder[i];
          final p2 = roundOrder[n - 1 - i];
          if (p1.id.startsWith('__bye') || p2.id.startsWith('__bye')) continue;
          matches.add(
            TournamentMatch(
              id: _uuid.v4(),
              tournamentId: tournament.id,
              roundNumber: round + 1,
              stageLabel: 'Poule ${g + 1} - Journée ${round + 1}',
              bracketSlot: BracketSlot.group,
              groupNumber: g + 1,
              position: position++,
              participantAId: p1.id,
              participantBId: p2.id,
              bestOf: tournament.bestOf,
            ),
          );
        }
        rotating.insert(0, rotating.removeLast());
      }
    }

    return matches;
  }

  /// Une fois toutes les poules terminées : construit la phase finale choisie par l'utilisateur
  /// (Top 4/8/16 selon l'effectif), en respectant un seeding croisé entre poules.
  EngineUpdateResult startFinalPhase(
    Tournament tournament,
    List<Participant> allParticipants,
    List<TournamentMatch> groupMatches,
  ) {
    final int groupCount = groupCountFor(allParticipants.length);
    final int defaultTopSize = allParticipants.length == 8 ? 4 : 8;
    final int targetTopSize = tournament.worldCupQualifiersPerGroup != null
        ? groupCount * tournament.worldCupQualifiersPerGroup!
        : defaultTopSize;
    final int qualifiersPerGroup = qualifiersPerGroupForTopSize(
      participantCount: allParticipants.length,
      topSize: targetTopSize,
    );

    // qualifiedByGroupRank[g][r] = participant classé r-ième (0-based) de la poule g (1-based).
    final Map<int, List<Participant>> qualifiedByGroupRank = {};
    final Map<String, Participant> byIdAll = {
      for (final p in allParticipants) p.id: p,
    };
    for (int g = 1; g <= groupCount; g++) {
      final groupMatchesFiltered = groupMatches
          .where((m) => m.groupNumber == g)
          .toList();
      List<Participant> groupParticipants = allParticipants
          .where((p) => p.groupNumber == g)
          .toList();
      if (groupParticipants.isEmpty) {
        final ids = <String>{
          for (final m in groupMatchesFiltered) ...[
            if (m.participantAId != null) m.participantAId!,
            if (m.participantBId != null) m.participantBId!,
          ],
        };
        groupParticipants = ids
            .map((id) => byIdAll[id])
            .whereType<Participant>()
            .toList();
      }
      final standings = EngineCommon.roundRobinStandings(
        groupParticipants,
        groupMatchesFiltered,
      );
      final Map<String, Participant> byId = {
        for (final p in groupParticipants) p.id: p,
      };
      qualifiedByGroupRank[g] = [
        for (int i = 0; i < qualifiersPerGroup && i < standings.length; i++)
          byId[standings[i].participantId]!,
      ];
    }

    // Table de seeding croisé : seed (1-based) -> (numéro de poule, rang 0-based dans la poule).
    // Ces seeds sont ensuite consommés par BracketUtils.firstRoundSeedPairs (paires [1,4],[2,3]
    // pour un Top 4, [1,8],[3,6],[2,7],[4,5] pour un Top 8) pour produire exactement le pairing
    // croisé imposé par le règlement.
    final Map<int, List<int>> seedMap = _seedMapFor(
      groupCount: groupCount,
      qualifiersPerGroup: qualifiersPerGroup,
    );

    final List<Participant> qualified = [];
    for (final entry in seedMap.entries) {
      final seed = entry.key;
      final group = entry.value[0];
      final rank = entry.value[1];
      final participant = qualifiedByGroupRank[group]![rank];
      participant.seed = seed;
      qualified.add(participant);
    }
    qualified.sort((a, b) => (a.seed ?? 0).compareTo(b.seed ?? 0));

    final int groupRounds = groupMatches
        .map((m) => m.roundNumber)
        .fold<int>(0, (a, b) => a > b ? a : b);
    final finalMatches = _topEngine.generateInitialMatches(
      tournament,
      qualified,
    );
    for (final m in finalMatches) {
      m.roundNumber += groupRounds;
    }

    return EngineUpdateResult(
      matchesToCreate: finalMatches,
      participantsToUpdate: qualified,
    );
  }

  Map<int, List<int>> _seedMapFor({
    required int groupCount,
    required int qualifiersPerGroup,
  }) {
    // [seed] => [groupNumber(1-based), groupRank(0-based)]
    if (groupCount == 2 && qualifiersPerGroup == 2) {
      // Top 4 (8 joueurs): 1A vs 2B, 2A vs 1B.
      return {
        1: [1, 0], // 1A
        4: [2, 1], // 2B
        2: [1, 1], // 2A
        3: [2, 0], // 1B
      };
    }
    if (groupCount == 2 && qualifiersPerGroup == 4) {
      // Top 8 (8 joueurs): A1-B4, A3-B2, A2-B3, A4-B1.
      return {
        1: [1, 0], // A1
        8: [2, 3], // B4
        3: [1, 2], // A3
        6: [2, 1], // B2
        2: [1, 1], // A2
        7: [2, 2], // B3
        4: [1, 3], // A4
        5: [2, 0], // B1
      };
    }
    if (groupCount == 4 && qualifiersPerGroup == 1) {
      // Top 4 (16 joueurs): A1-D1, B1-C1.
      return {
        1: [1, 0], // A1
        4: [4, 0], // D1
        2: [2, 0], // B1
        3: [3, 0], // C1
      };
    }
    if (groupCount == 4 && qualifiersPerGroup == 2) {
      // Top 8 (16 joueurs): split des #1/#2 pour éviter les retrouvailles de poule
      // avant la finale.
      return {
        1: [1, 0], // A1
        8: [4, 1], // D2
        3: [3, 0], // C1
        6: [2, 1], // B2
        2: [2, 0], // B1
        7: [3, 1], // C2
        4: [4, 0], // D1
        5: [1, 1], // A2
      };
    }
    if (groupCount == 4 && qualifiersPerGroup == 4) {
      // Top 16 (16 joueurs): répartition anti-rematch de poule en quarts.
      return {
        1: [1, 0], // A1
        16: [4, 3], // D4
        5: [3, 1], // C2
        12: [2, 2], // B3
        7: [2, 1], // B2
        10: [3, 2], // C3
        3: [4, 0], // D1
        14: [1, 3], // A4
        2: [2, 0], // B1
        15: [3, 3], // C4
        6: [4, 1], // D2
        11: [1, 2], // A3
        8: [3, 0], // C1
        9: [2, 3], // B4
        4: [1, 1], // A2
        13: [4, 2], // D3
      };
    }
    throw ArgumentError(
      'Configuration non supportée: $groupCount poules, $qualifiersPerGroup qualifiés/poule.',
    );
  }

  bool groupPhaseComplete(List<TournamentMatch> matches) {
    final groupMatches = matches.where(
      (m) => m.bracketSlot == BracketSlot.group,
    );
    if (groupMatches.isEmpty) return false;
    return groupMatches.every((m) => m.status == MatchStatus.completed);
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
    if (match.bracketSlot != BracketSlot.group) {
      return _topEngine.reportResult(
        tournament: tournament,
        participants: participants,
        allMatches: allMatches,
        match: match,
        gamesA: gamesA,
        gamesB: gamesB,
        isDraw: isDraw,
      );
    }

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
    final finalMatches = matches
        .where((m) => m.bracketSlot != BracketSlot.group)
        .toList();
    if (finalMatches.isNotEmpty) {
      return _topEngine.computeStandings(
        tournament,
        participants,
        finalMatches,
      );
    }
    return EngineCommon.roundRobinStandings(participants, matches);
  }

  @override
  bool isTournamentComplete(
    Tournament tournament,
    List<TournamentMatch> matches,
  ) {
    final finalMatches = matches
        .where((m) => m.bracketSlot != BracketSlot.group)
        .toList();
    if (finalMatches.isEmpty) return false;
    return _topEngine.isTournamentComplete(tournament, finalMatches);
  }
}
