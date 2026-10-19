import 'package:uuid/uuid.dart';

import '../../models/enums.dart';
import '../../models/participant.dart';
import '../../models/standing_entry.dart';
import '../../models/tournament.dart';
import '../../models/tournament_match.dart';
import 'engine_result.dart';
import 'tournament_engine.dart';

/// Format "Montée / Descente" : tables numérotées de 1 à x, le gagnant d'une table monte
/// (table numéro - 1), le perdant descend (table numéro + 1). Table 1 : le gagnant y reste.
/// Dernière table : le perdant y reste. Le classement final se lit directement sur les
/// résultats du dernier round joué (pas de partie supplémentaire nécessaire) :
/// 1er = vainqueur table 1 / 2e = joueur qui vient d'y monter / 3e = joueur qui vient de
/// descendre à la table 2 / 4e = joueur qui vient d'y monter / etc.
class LadderEngine implements TournamentEngine {
  final Uuid _uuid = const Uuid();

  int _tablesCountFor(int participantCount) => (participantCount + 1) ~/ 2;

  @override
  List<TournamentMatch> generateInitialMatches(
    Tournament tournament,
    List<Participant> participants,
  ) {
    final sorted = List<Participant>.of(participants)
      ..sort((a, b) => (a.seed ?? 0).compareTo(b.seed ?? 0));

    final int tablesCount = _tablesCountFor(sorted.length);
    final List<TournamentMatch> matches = [];

    for (int t = 1; t <= tablesCount; t++) {
      final int idxA = (t - 1) * 2;
      final int idxB = idxA + 1;
      final Participant a = sorted[idxA];
      final Participant? b = idxB < sorted.length ? sorted[idxB] : null;

      matches.add(
        TournamentMatch(
          id: _uuid.v4(),
          tournamentId: tournament.id,
          roundNumber: 1,
          stageLabel: 'Table $t - Ronde 1',
          bracketSlot: BracketSlot.group,
          tableNumber: t,
          position: t - 1,
          participantAId: a.id,
          participantBId: b?.id,
          bestOf: tournament.bestOf,
          status: b == null ? MatchStatus.completed : MatchStatus.pending,
          winnerParticipantId: b == null ? a.id : null,
          gamesWonA: b == null ? tournament.bestOf.gamesToWin : 0,
          completedAt: b == null ? DateTime.now() : null,
        ),
      );
    }

    return matches;
  }

  /// Génère le round suivant à partir des résultats du round précédent (mouvements de tables).
  List<TournamentMatch> generateNextLadderRound(
    Tournament tournament,
    List<TournamentMatch> previousRoundMatches,
    int nextRoundNumber,
  ) {
    final int tablesCount = previousRoundMatches.length;
    final Map<int, TournamentMatch> byTable = {
      for (final m in previousRoundMatches) (m.tableNumber ?? 0): m,
    };

    // Pour chaque table du round précédent : déterminer gagnant et perdant.
    String? winnerOf(int table) {
      final m = byTable[table];
      if (m == null) return null;
      return m.winnerParticipantId;
    }

    String? loserOf(int table) {
      final m = byTable[table];
      if (m == null) return null;
      if (m.participantBId == null) return null; // bye : pas de perdant
      return m.winnerParticipantId == m.participantAId
          ? m.participantBId
          : m.participantAId;
    }

    final List<TournamentMatch> newMatches = [];

    if (tablesCount == 1) {
      // Cas dégénéré : une seule table, les mêmes joueurs se rejouent.
      final m = byTable[1]!;
      newMatches.add(
        TournamentMatch(
          id: _uuid.v4(),
          tournamentId: tournament.id,
          roundNumber: nextRoundNumber,
          stageLabel: 'Table 1 - Ronde $nextRoundNumber',
          bracketSlot: BracketSlot.group,
          tableNumber: 1,
          position: 0,
          participantAId: m.participantAId,
          participantBId: m.participantBId,
          bestOf: tournament.bestOf,
        ),
      );
      return newMatches;
    }

    for (int t = 1; t <= tablesCount; t++) {
      String? pA;
      String? pB;
      if (t == 1) {
        pA = winnerOf(1); // reste
        pB = winnerOf(2); // monte
      } else if (t == tablesCount) {
        pA = loserOf(t - 1); // descend
        pB = loserOf(t); // reste
      } else {
        pA = loserOf(t - 1); // descend
        pB = winnerOf(t + 1); // monte
      }

      newMatches.add(
        TournamentMatch(
          id: _uuid.v4(),
          tournamentId: tournament.id,
          roundNumber: nextRoundNumber,
          stageLabel: 'Table $t - Ronde $nextRoundNumber',
          bracketSlot: BracketSlot.group,
          tableNumber: t,
          position: t - 1,
          participantAId: pA,
          participantBId: pB,
          bestOf: tournament.bestOf,
          status: (pA == null || pB == null)
              ? MatchStatus.completed
              : MatchStatus.pending,
          winnerParticipantId: (pA == null || pB == null) ? (pA ?? pB) : null,
          gamesWonA: (pA != null && pB == null)
              ? tournament.bestOf.gamesToWin
              : 0,
          gamesWonB: (pB != null && pA == null)
              ? tournament.bestOf.gamesToWin
              : 0,
          completedAt: (pA == null || pB == null) ? DateTime.now() : null,
        ),
      );
    }

    return newMatches;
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
    match.isDraw = false; // pas de nul en montée/descente
    match.status = MatchStatus.completed;
    match.completedAt = DateTime.now();
    match.winnerParticipantId = gamesA > gamesB
        ? match.participantAId
        : match.participantBId;

    return EngineUpdateResult(matchesToUpdate: [match]);
  }

  @override
  List<StandingEntry> computeStandings(
    Tournament tournament,
    List<Participant> participants,
    List<TournamentMatch> matches,
  ) {
    final Map<String, StandingEntry> entries = {
      for (final p in participants) p.id: StandingEntry(participantId: p.id),
    };

    // Le classement final se base uniquement sur le dernier round entièrement joué.
    final int maxRound = matches
        .map((m) => m.roundNumber)
        .fold<int>(0, (a, b) => a > b ? a : b);
    List<TournamentMatch> lastCompleteRound = [];
    for (int r = maxRound; r >= 1; r--) {
      final roundMatches = matches.where((m) => m.roundNumber == r).toList();
      if (roundMatches.isNotEmpty &&
          roundMatches.every((m) => m.status == MatchStatus.completed)) {
        lastCompleteRound = roundMatches;
        break;
      }
    }

    if (lastCompleteRound.isEmpty) {
      return entries.values.toList();
    }

    lastCompleteRound.sort(
      (a, b) => (a.tableNumber ?? 0).compareTo(b.tableNumber ?? 0),
    );
    final int tablesCount = lastCompleteRound.length;
    final Map<int, TournamentMatch> byTable = {
      for (final m in lastCompleteRound) (m.tableNumber ?? 0): m,
    };

    int rank = 1;
    final List<String> orderedIds = [];

    // rang 1 : vainqueur table 1 (reste).
    final table1 = byTable[1];
    if (table1?.winnerParticipantId != null)
      orderedIds.add(table1!.winnerParticipantId!);

    String? loserOfTable(TournamentMatch? m) {
      if (m == null || m.participantBId == null) return null;
      return m.winnerParticipantId == m.participantAId
          ? m.participantBId
          : m.participantAId;
    }

    for (int t = 2; t <= tablesCount; t++) {
      final winner = byTable[t]?.winnerParticipantId; // monte à la table t-1
      if (winner != null) orderedIds.add(winner);
      final loser = loserOfTable(byTable[t - 1]); // descend à la table t
      if (loser != null) orderedIds.add(loser);
    }
    // Dernière table : le perdant y reste, classé en tout dernier.
    final lastLoser = loserOfTable(byTable[tablesCount]);
    if (lastLoser != null) orderedIds.add(lastLoser);

    for (final id in orderedIds) {
      final entry = entries[id];
      if (entry != null && entry.rank == 0) {
        entry.rank = rank++;
      }
    }
    // Sécurité : participants non couverts (byes multiples) classés à la suite.
    for (final e in entries.values) {
      if (e.rank == 0) e.rank = rank++;
    }

    return entries.values.toList()..sort((a, b) => a.rank.compareTo(b.rank));
  }

  @override
  bool isTournamentComplete(
    Tournament tournament,
    List<TournamentMatch> matches,
  ) {
    final int totalRounds = tournament.ladderTotalRounds ?? 0;
    if (totalRounds == 0) return false;
    final lastRoundMatches = matches
        .where((m) => m.roundNumber == totalRounds)
        .toList();
    if (lastRoundMatches.isEmpty) return false;
    return lastRoundMatches.every((m) => m.status == MatchStatus.completed);
  }
}
