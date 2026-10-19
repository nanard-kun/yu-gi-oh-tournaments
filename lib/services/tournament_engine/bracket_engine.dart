import 'package:uuid/uuid.dart';

import '../../models/enums.dart';
import '../../models/participant.dart';
import '../../models/standing_entry.dart';
import '../../models/tournament.dart';
import '../../models/tournament_match.dart';
import '../../utils/bracket_utils.dart';
import 'engine_result.dart';
import 'tournament_engine.dart';

/// Format "Bracket" : double élimination façon esport.
/// - Main bracket (winner bracket) : élimination simple classique.
/// - Looser bracket : les perdants du main bracket y sont reversés et s'affrontent
///   jusqu'à désigner un finaliste "looser".
/// - Grand Final : vainqueur main bracket vs vainqueur looser bracket.
///   Le vainqueur du main bracket n'a besoin de gagner qu'une fois.
///   Le vainqueur du looser bracket doit gagner 2 fois (reset de la finale, puis victoire décisive).
class BracketEngine implements TournamentEngine {
  final Uuid _uuid = const Uuid();

  @override
  List<TournamentMatch> generateInitialMatches(
    Tournament tournament,
    List<Participant> participants,
  ) {
    final int n = BracketUtils.paddedSizeFor(participants.length);
    final int k = BracketUtils.roundsFor(n); // nombre de rounds du main bracket

    final Map<int, Participant?> bySeed = {
      for (final p in participants) (p.seed ?? 0): p,
    };

    final List<TournamentMatch> all = [];

    // ---- Main bracket (winner bracket) ----
    // Appariement du round 1 par seed façon bracket compétitif (1v8, 2v7, 3v6, 4v5, ...) :
    // seeds éloignés se rencontrent en premier pour éviter les confrontations de haut de
    // tableau trop tôt (même logique que le format Top).
    final List<List<TournamentMatch>> wbRounds = [];
    final seedPairs = BracketUtils.firstRoundSeedPairs(n);
    final List<TournamentMatch> wbRound1 = [];
    for (int i = 0; i < seedPairs.length; i++) {
      final pair = seedPairs[i];
      wbRound1.add(
        TournamentMatch(
          id: _uuid.v4(),
          tournamentId: tournament.id,
          roundNumber: 1,
          stageLabel: 'Main Bracket - Round 1',
          bracketSlot: BracketSlot.mainBracket,
          position: i,
          participantAId: bySeed[pair[0]]?.id,
          participantBId: bySeed[pair[1]]?.id,
          bestOf: tournament.bestOf,
        ),
      );
    }
    wbRounds.add(wbRound1);
    for (int r = 2; r <= k; r++) {
      final int count = wbRounds[r - 2].length ~/ 2;
      final List<TournamentMatch> round = [];
      for (int i = 0; i < count; i++) {
        round.add(
          TournamentMatch(
            id: _uuid.v4(),
            tournamentId: tournament.id,
            roundNumber: r,
            stageLabel: r == k
                ? 'Main Bracket - Finale'
                : 'Main Bracket - Round $r',
            bracketSlot: BracketSlot.mainBracket,
            position: i,
            bestOf: tournament.bestOf,
          ),
        );
      }
      wbRounds.add(round);
    }
    for (int r = 0; r < wbRounds.length - 1; r++) {
      final current = wbRounds[r];
      final next = wbRounds[r + 1];
      for (int i = 0; i < current.length; i++) {
        current[i].nextMatchId = next[i ~/ 2].id;
        current[i].nextMatchSlot = (i % 2 == 0) ? 'A' : 'B';
      }
    }
    for (final round in wbRounds) {
      all.addAll(round);
    }

    // ---- Looser bracket ----
    // k-1 paires de rounds (consolidation + drop-in), sauf si k==1 (pas de looser bracket, 2 joueurs).
    final List<List<TournamentMatch>> lbRounds = [];
    if (k >= 2) {
      for (int i = 1; i <= k - 1; i++) {
        // Round de consolidation (2i-1)
        final int consolCount = n ~/ (1 << (i + 1));
        final List<TournamentMatch> consolRound = [];
        for (int j = 0; j < consolCount; j++) {
          consolRound.add(
            TournamentMatch(
              id: _uuid.v4(),
              tournamentId: tournament.id,
              roundNumber: (2 * i) - 1,
              stageLabel: 'Looser Bracket - Round ${(2 * i) - 1}',
              bracketSlot: BracketSlot.looserBracket,
              position: j,
              bestOf: tournament.bestOf,
            ),
          );
        }
        lbRounds.add(consolRound);

        // Round de drop-in (2i)
        final int dropinCount = n ~/ (1 << (i + 1));
        final List<TournamentMatch> dropinRound = [];
        for (int j = 0; j < dropinCount; j++) {
          dropinRound.add(
            TournamentMatch(
              id: _uuid.v4(),
              tournamentId: tournament.id,
              roundNumber: 2 * i,
              stageLabel: 'Looser Bracket - Round ${2 * i}',
              bracketSlot: BracketSlot.looserBracket,
              position: j,
              bestOf: tournament.bestOf,
            ),
          );
        }
        lbRounds.add(dropinRound);
      }
    }

    // Wiring : WB round1 losers -> LB round1 (consolidation) en paires adjacentes.
    if (lbRounds.isNotEmpty) {
      final lb1 = lbRounds[0];
      for (int i = 0; i < wbRound1.length; i++) {
        final lbMatch = lb1[i ~/ 2];
        wbRound1[i].looserNextMatchId = lbMatch.id;
        wbRound1[i].looserNextMatchSlot = (i % 2 == 0) ? 'A' : 'B';
      }
    }

    // Wiring interne looser bracket : consolidation(2i-1) winners -> dropin(2i) slot A (adjacent
    // pairing already 1:1 donc slot A), WB round(i+1) losers -> dropin(2i) slot B.
    for (int i = 1; i <= k - 1; i++) {
      final consolRound =
          lbRounds[(2 * i) - 2]; // index 0-based: round(2i-1) -> index 2i-2
      final dropinRound = lbRounds[(2 * i) - 1]; // round(2i) -> index 2i-1
      for (int j = 0; j < consolRound.length; j++) {
        consolRound[j].nextMatchId = dropinRound[j].id;
        consolRound[j].nextMatchSlot = 'A';
      }
      // WB round (i+1) losers tombent en slot B du dropin round, dans l'ordre des matchs.
      final wbRoundNext =
          wbRounds[i]; // wbRounds[i] = round (i+1), 0-based index i
      for (int j = 0; j < wbRoundNext.length; j++) {
        wbRoundNext[j].looserNextMatchId = dropinRound[j].id;
        wbRoundNext[j].looserNextMatchSlot = 'B';
      }
      // Wiring vers le round de consolidation suivant (si existe).
      if (i < k - 1) {
        final nextConsolRound = lbRounds[(2 * (i + 1)) - 2];
        for (int j = 0; j < dropinRound.length; j++) {
          dropinRound[j].nextMatchId = nextConsolRound[j ~/ 2].id;
          dropinRound[j].nextMatchSlot = (j % 2 == 0) ? 'A' : 'B';
        }
      }
    }

    for (final round in lbRounds) {
      all.addAll(round);
    }

    // ---- Grand Final + reset ----
    final grandFinal = TournamentMatch(
      id: _uuid.v4(),
      tournamentId: tournament.id,
      roundNumber: k + 1,
      stageLabel: 'Grand Final',
      bracketSlot: BracketSlot.grandFinal,
      position: 0,
      bestOf: tournament.bestOf,
    );
    final grandFinalReset = TournamentMatch(
      id: _uuid.v4(),
      tournamentId: tournament.id,
      roundNumber: k + 2,
      stageLabel: 'Grand Final (Reset)',
      bracketSlot: BracketSlot.grandFinalReset,
      position: 0,
      bestOf: tournament.bestOf,
    );
    grandFinal.nextMatchId = grandFinalReset.id;
    grandFinal.nextMatchSlot =
        'B'; // si le looser bracket gagne, reset : il redevient slot B

    // Le vainqueur du main bracket (WB final) va en slot A de la Grand Final.
    wbRounds.last.first.nextMatchId = grandFinal.id;
    wbRounds.last.first.nextMatchSlot = 'A';

    // Le vainqueur du looser bracket (dernier round LB) va en slot B de la Grand Final.
    if (lbRounds.isNotEmpty) {
      final lbFinal = lbRounds.last;
      lbFinal.first.nextMatchId = grandFinal.id;
      lbFinal.first.nextMatchSlot = 'B';
    } else {
      // k==1 : pas de looser bracket, cas dégénéré à 2 joueurs -> pas de grand final nécessaire.
    }

    all.add(grandFinal);
    all.add(grandFinalReset);

    _resolveByesCascade(all);

    return all;
  }

  List<TournamentMatch> _resolveByesCascade(List<TournamentMatch> matches) {
    final Set<TournamentMatch> touched = {};
    bool changed = true;
    while (changed) {
      changed = false;
      for (final m in matches) {
        if (m.status == MatchStatus.completed) continue;
        if (m.bracketSlot == BracketSlot.grandFinal ||
            m.bracketSlot == BracketSlot.grandFinalReset) {
          continue;
        }
        final hasA = m.participantAId != null;
        final hasB = m.participantBId != null;
        if (!hasA && !hasB) {
          final canReceiveA = _slotCanStillReceiveParticipant(m, 'A', matches);
          final canReceiveB = _slotCanStillReceiveParticipant(m, 'B', matches);
          if (!canReceiveA && !canReceiveB) {
            // Match mort : aucun des 2 slots ne pourra être alimenté.
            // On le clôture pour débloquer les byes dépendants en aval.
            m.status = MatchStatus.completed;
            m.completedAt = DateTime.now();
            touched.add(m);
            changed = true;
          }
          continue;
        }
        if (hasA != hasB) {
          final missingSlot = hasA ? 'B' : 'A';
          if (_slotCanStillReceiveParticipant(m, missingSlot, matches)) {
            continue;
          }
          m.status = MatchStatus.completed;
          m.winnerParticipantId = hasA ? m.participantAId : m.participantBId;
          // Bye : victoire automatique 2-0 (ou équivalent du BO configuré).
          m.gamesWonA = hasA ? m.bestOf.gamesToWin : 0;
          m.gamesWonB = hasB ? m.bestOf.gamesToWin : 0;
          m.completedAt = DateTime.now();
          touched.add(m);
          touched.addAll(_advance(m, matches));
          changed = true;
        }
      }
    }
    return touched.toList();
  }

  bool _isSourceForSlot(
    TournamentMatch source,
    TournamentMatch target,
    String targetSlot,
  ) {
    return (source.nextMatchId == target.id &&
            source.nextMatchSlot == targetSlot) ||
        (source.looserNextMatchId == target.id &&
            source.looserNextMatchSlot == targetSlot);
  }

  String? _participantFromSourceForSlot(
    TournamentMatch source,
    TournamentMatch target,
    String targetSlot,
  ) {
    if (source.nextMatchId == target.id && source.nextMatchSlot == targetSlot) {
      return source.winnerParticipantId;
    }
    if (source.looserNextMatchId == target.id &&
        source.looserNextMatchSlot == targetSlot) {
      if (source.winnerParticipantId == null) return null;
      return source.winnerParticipantId == source.participantAId
          ? source.participantBId
          : source.participantAId;
    }
    return null;
  }

  bool _slotCanStillReceiveParticipant(
    TournamentMatch target,
    String targetSlot,
    List<TournamentMatch> matches,
  ) {
    final sources = matches
        .where((m) => _isSourceForSlot(m, target, targetSlot))
        .toList();
    if (sources.isEmpty) return false;
    if (sources.any((m) => m.status != MatchStatus.completed)) return true;
    return sources
        .map(
          (source) => _participantFromSourceForSlot(source, target, targetSlot),
        )
        .any((id) => id != null);
  }

  List<TournamentMatch> _advance(
    TournamentMatch match,
    List<TournamentMatch> matches,
  ) {
    final List<TournamentMatch> touched = [];
    if (match.nextMatchId == null || match.winnerParticipantId == null)
      return touched;
    final winnerId = match.winnerParticipantId;
    final loserId = winnerId == match.participantAId
        ? match.participantBId
        : match.participantAId;

    final next = matches.firstWhere((m) => m.id == match.nextMatchId);
    if (match.nextMatchSlot == 'A') {
      next.participantAId = winnerId;
    } else {
      next.participantBId = winnerId;
    }
    touched.add(next);

    if (match.looserNextMatchId != null && loserId != null) {
      final lbNext = matches.firstWhere((m) => m.id == match.looserNextMatchId);
      if (match.looserNextMatchSlot == 'A') {
        lbNext.participantAId = loserId;
      } else {
        lbNext.participantBId = loserId;
      }
      touched.add(lbNext);
    }
    return touched;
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
    match.status = MatchStatus.completed;
    match.completedAt = DateTime.now();
    match.isDraw = false;
    match.winnerParticipantId = gamesA > gamesB
        ? match.participantAId
        : match.participantBId;

    final List<TournamentMatch> toUpdate = [match];

    if (match.bracketSlot == BracketSlot.grandFinal) {
      final winnerIsMainBracketChamp =
          match.winnerParticipantId == match.participantAId;
      if (winnerIsMainBracketChamp) {
        // Le champion du main bracket gagne du premier coup : tournoi terminé.
        // On marque le match reset comme non nécessaire (laissé vide/annulé).
        return EngineUpdateResult(matchesToUpdate: toUpdate);
      } else {
        // Reset : le finaliste du looser bracket a gagné, il faut rejouer une dernière fois.
        final reset = allMatches.firstWhere((m) => m.id == match.nextMatchId);
        reset.participantAId = match.participantAId; // champion main bracket
        reset.participantBId = match.participantBId; // champion looser bracket
        toUpdate.add(reset);
      }
      return EngineUpdateResult(matchesToUpdate: toUpdate);
    }

    if (match.bracketSlot == BracketSlot.grandFinalReset) {
      return EngineUpdateResult(matchesToUpdate: toUpdate);
    }

    // Main bracket ou looser bracket standard : propager vainqueur (+perdant si looser bracket cible).
    final Set<TournamentMatch> touched = {match};
    touched.addAll(_advance(match, allMatches));
    touched.addAll(_resolveByesCascade(allMatches));
    if (match.nextMatchId != null) {
      touched.add(allMatches.firstWhere((m) => m.id == match.nextMatchId));
    }
    if (match.looserNextMatchId != null) {
      touched.add(
        allMatches.firstWhere((m) => m.id == match.looserNextMatchId),
      );
    }
    toUpdate.addAll(touched);

    return EngineUpdateResult(matchesToUpdate: toUpdate.toSet().toList());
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

    for (final m in matches) {
      if (m.status != MatchStatus.completed ||
          m.participantAId == null ||
          m.participantBId == null) {
        continue;
      }
      final aEntry = entries[m.participantAId];
      final bEntry = entries[m.participantBId];
      aEntry?.gamesWon += m.gamesWonA;
      aEntry?.gamesLost += m.gamesWonB;
      bEntry?.gamesWon += m.gamesWonB;
      bEntry?.gamesLost += m.gamesWonA;
      final winner = m.winnerParticipantId;
      final loser = winner == m.participantAId
          ? m.participantBId
          : m.participantAId;
      if (winner != null) entries[winner]?.matchWins++;
      if (loser != null) entries[loser]?.matchLosses++;
    }

    int rank = 1;
    final reset = matches.where(
      (m) => m.bracketSlot == BracketSlot.grandFinalReset,
    );
    final gf = matches.where(
      (m) =>
          m.bracketSlot == BracketSlot.grandFinal &&
          m.status == MatchStatus.completed,
    );

    String? championId;
    String? runnerUpId;
    if (reset.isNotEmpty && reset.first.status == MatchStatus.completed) {
      championId = reset.first.winnerParticipantId;
      runnerUpId = championId == reset.first.participantAId
          ? reset.first.participantBId
          : reset.first.participantAId;
    } else if (gf.isNotEmpty) {
      final f = gf.first;
      final winnerIsMain = f.winnerParticipantId == f.participantAId;
      if (winnerIsMain) {
        championId = f.winnerParticipantId;
        runnerUpId = f.participantBId;
      }
      // sinon en attente du match reset
    }
    if (championId != null) entries[championId]?.rank = rank++;
    if (runnerUpId != null) entries[runnerUpId]?.rank = rank++;

    final remaining = entries.values.where((e) => e.rank == 0).toList()
      ..sort((a, b) => b.matchWins.compareTo(a.matchWins));
    for (final e in remaining) {
      e.rank = rank++;
    }

    return entries.values.toList()..sort((a, b) => a.rank.compareTo(b.rank));
  }

  @override
  bool isTournamentComplete(
    Tournament tournament,
    List<TournamentMatch> matches,
  ) {
    final reset = matches
        .where((m) => m.bracketSlot == BracketSlot.grandFinalReset)
        .first;
    final gf = matches
        .where((m) => m.bracketSlot == BracketSlot.grandFinal)
        .first;
    if (gf.status != MatchStatus.completed) return false;
    final winnerIsMain = gf.winnerParticipantId == gf.participantAId;
    if (winnerIsMain) return true; // pas besoin de reset
    return reset.status == MatchStatus.completed;
  }
}
