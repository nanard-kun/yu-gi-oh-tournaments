import 'package:uuid/uuid.dart';

import '../../models/enums.dart';
import '../../models/participant.dart';
import '../../models/standing_entry.dart';
import '../../models/tournament.dart';
import '../../models/tournament_match.dart';
import '../../utils/bracket_utils.dart';
import 'engine_result.dart';
import 'tournament_engine.dart';

/// Format "Top" : élimination directe façon coupe du monde (1/8, 1/4, 1/2, petite finale, finale).
/// Réutilisé également pour la phase finale du format "Coupe du monde".
class TopEngine implements TournamentEngine {
  final Uuid _uuid = const Uuid();

  String _stageLabelForRound(int size, int roundIndex, int totalRounds) {
    // roundIndex 1-based. Le dernier round est la finale, l'avant dernier round produit
    // aussi la petite finale (gérée séparément).
    final int matchesInRound = size ~/ (1 << roundIndex);
    if (roundIndex == totalRounds) return 'Finale';
    switch (matchesInRound) {
      case 1:
        return 'Demi-finale';
      case 2:
        return 'Quart de finale';
      case 4:
        return 'Huitième de finale';
      case 8:
        return 'Seizième de finale';
      default:
        return 'Round $roundIndex';
    }
  }

  @override
  List<TournamentMatch> generateInitialMatches(
    Tournament tournament,
    List<Participant> participants,
  ) {
    final int size = BracketUtils.paddedSizeFor(participants.length);
    final seedPairs = BracketUtils.firstRoundSeedPairs(size);
    final totalRounds = BracketUtils.roundsFor(size);

    // Map seed -> participant (les seeds au delà de l'effectif réel = bye).
    final Map<int, Participant?> bySeed = {
      for (final p in participants) (p.seed ?? 0): p,
    };

    final List<List<TournamentMatch>> roundsMatches = [];

    // Round 1
    final List<TournamentMatch> round1 = [];
    for (int i = 0; i < seedPairs.length; i++) {
      final pair = seedPairs[i];
      final pA = bySeed[pair[0]];
      final pB = bySeed[pair[1]];
      round1.add(
        TournamentMatch(
          id: _uuid.v4(),
          tournamentId: tournament.id,
          roundNumber: 1,
          stageLabel: _stageLabelForRound(size, 1, totalRounds),
          bracketSlot: BracketSlot.mainBracket,
          position: i,
          participantAId: pA?.id,
          participantBId: pB?.id,
          bestOf: tournament.bestOf,
        ),
      );
    }
    roundsMatches.add(round1);

    // Rounds suivants (vides, remplis au fur et à mesure des résultats).
    for (int r = 2; r <= totalRounds; r++) {
      final int matchesCount = roundsMatches[r - 2].length ~/ 2;
      final List<TournamentMatch> round = [];
      for (int i = 0; i < matchesCount; i++) {
        round.add(
          TournamentMatch(
            id: _uuid.v4(),
            tournamentId: tournament.id,
            roundNumber: r,
            stageLabel: _stageLabelForRound(size, r, totalRounds),
            bracketSlot: BracketSlot.mainBracket,
            position: i,
            bestOf: tournament.bestOf,
          ),
        );
      }
      roundsMatches.add(round);
    }

    // Lier chaque match au match suivant (adjacent pairing).
    for (int r = 0; r < roundsMatches.length - 1; r++) {
      final current = roundsMatches[r];
      final next = roundsMatches[r + 1];
      for (int i = 0; i < current.length; i++) {
        final nextMatch = next[i ~/ 2];
        current[i].nextMatchId = nextMatch.id;
        current[i].nextMatchSlot = (i % 2 == 0) ? 'A' : 'B';
      }
    }

    // Petite finale : entre les 2 perdants du round précédant la finale (si size >= 4).
    // Elle doit apparaître comme un round à part entière, après les demi-finales et
    // avant la finale : on décale donc la finale d'un round pour lui laisser sa place.
    final List<TournamentMatch> allMatches = [
      for (final r in roundsMatches) ...r,
    ];
    if (size >= 4) {
      final semiRound = roundsMatches[roundsMatches.length - 2];
      final finalMatch = roundsMatches.last.first;
      finalMatch.roundNumber = totalRounds + 1;
      allMatches.add(
        TournamentMatch(
          id: _uuid.v4(),
          tournamentId: tournament.id,
          roundNumber: totalRounds,
          stageLabel: 'Petite finale',
          bracketSlot: BracketSlot.thirdPlace,
          position: semiRound.length, // après les matchs du round précédent
          bestOf: tournament.bestOf,
        ),
      );
    }

    // Résoudre immédiatement les byes en cascade (auto-avance des joueurs sans adversaire).
    _resolveByesCascade(allMatches);

    return allMatches;
  }

  bool _isSourceForSlot(
    TournamentMatch source,
    TournamentMatch target,
    String targetSlot,
  ) {
    return source.nextMatchId == target.id &&
        source.nextMatchSlot == targetSlot;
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
    return sources.any((m) => m.winnerParticipantId != null);
  }

  /// Fait avancer automatiquement les joueurs bénéficiant d'un bye seulement quand
  /// le slot adverse ne peut plus être alimenté.
  List<TournamentMatch> _resolveByesCascade(List<TournamentMatch> matches) {
    final Set<TournamentMatch> touched = {};
    bool changed = true;
    while (changed) {
      changed = false;
      for (final m in matches) {
        if (m.status == MatchStatus.completed) continue;
        if (m.bracketSlot == BracketSlot.thirdPlace) continue;
        final hasA = m.participantAId != null;
        final hasB = m.participantBId != null;
        if (hasA != hasB) {
          final missingSlot = hasA ? 'B' : 'A';
          if (_slotCanStillReceiveParticipant(m, missingSlot, matches)) {
            continue;
          }
          // Bye : A avance automatiquement, victoire 2-0 (ou équivalent du BO).
          m.status = MatchStatus.completed;
          m.winnerParticipantId = hasA ? m.participantAId : m.participantBId;
          m.gamesWonA = hasA ? m.bestOf.gamesToWin : 0;
          m.gamesWonB = hasB ? m.bestOf.gamesToWin : 0;
          m.completedAt = DateTime.now();
          touched.add(m);
          final next = _advanceWinner(m, matches);
          if (next != null) touched.add(next);
          changed = true;
        }
      }
    }
    return touched.toList();
  }

  TournamentMatch? _advanceWinner(
    TournamentMatch match,
    List<TournamentMatch> matches,
  ) {
    if (match.nextMatchId == null || match.winnerParticipantId == null)
      return null;
    final next = matches.firstWhere((m) => m.id == match.nextMatchId);
    if (match.nextMatchSlot == 'A') {
      next.participantAId = match.winnerParticipantId;
    } else {
      next.participantBId = match.winnerParticipantId;
    }
    return next;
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
    match.isDraw = false; // pas de nul en élimination directe
    match.winnerParticipantId = gamesA > gamesB
        ? match.participantAId
        : match.participantBId;

    final Set<TournamentMatch> touched = {match};

    // Propager le vainqueur vers le match suivant.
    if (match.nextMatchId != null) {
      final next = _advanceWinner(match, allMatches);
      if (next != null) touched.add(next);
    }

    // Si ce match est une demi-finale (celle qui alimente directement la finale),
    // placer le perdant en petite finale. On identifie la finale par le fait qu'elle
    // n'a pas de nextMatchId (dernier match du main bracket), indépendamment du
    // roundNumber (décalé pour laisser sa place à la petite finale).
    final finalCandidates = allMatches.where(
      (m) => m.bracketSlot == BracketSlot.mainBracket && m.nextMatchId == null,
    );
    final bool isSemiFinal =
        match.bracketSlot == BracketSlot.mainBracket &&
        finalCandidates.isNotEmpty &&
        match.nextMatchId == finalCandidates.first.id;
    if (isSemiFinal) {
      final thirdPlace = allMatches.where(
        (m) => m.bracketSlot == BracketSlot.thirdPlace,
      );
      if (thirdPlace.isNotEmpty) {
        final tp = thirdPlace.first;
        final loserId = match.winnerParticipantId == match.participantAId
            ? match.participantBId
            : match.participantAId;
        if (tp.participantAId == null) {
          tp.participantAId = loserId;
        } else {
          tp.participantBId = loserId;
        }
        touched.add(tp);
      }
    }

    touched.addAll(_resolveByesCascade(allMatches));

    return EngineUpdateResult(matchesToUpdate: touched.toList());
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

    final finalMatch = matches.where(
      (m) =>
          m.bracketSlot == BracketSlot.mainBracket &&
          m.nextMatchId == null &&
          m.status == MatchStatus.completed,
    );
    final thirdPlaceMatch = matches.where(
      (m) =>
          m.bracketSlot == BracketSlot.thirdPlace &&
          m.status == MatchStatus.completed,
    );

    for (final m in matches) {
      if (m.status != MatchStatus.completed ||
          m.participantAId == null ||
          m.participantBId == null) {
        continue;
      }
      final aEntry = entries[m.participantAId];
      final bEntry = entries[m.participantBId];
      if (aEntry != null) {
        aEntry.gamesWon += m.gamesWonA;
        aEntry.gamesLost += m.gamesWonB;
      }
      if (bEntry != null) {
        bEntry.gamesWon += m.gamesWonB;
        bEntry.gamesLost += m.gamesWonA;
      }
      final winner = m.winnerParticipantId;
      final loser = winner == m.participantAId
          ? m.participantBId
          : m.participantAId;
      if (winner != null && entries[winner] != null)
        entries[winner]!.matchWins++;
      if (loser != null && entries[loser] != null)
        entries[loser]!.matchLosses++;
    }

    int rank = 1;
    if (finalMatch.isNotEmpty) {
      final f = finalMatch.first;
      entries[f.winnerParticipantId]?.rank = rank++;
      final loserFinal = f.winnerParticipantId == f.participantAId
          ? f.participantBId
          : f.participantAId;
      entries[loserFinal]?.rank = rank++;
    }
    if (thirdPlaceMatch.isNotEmpty) {
      final tp = thirdPlaceMatch.first;
      entries[tp.winnerParticipantId]?.rank = rank++;
      final loserTp = tp.winnerParticipantId == tp.participantAId
          ? tp.participantBId
          : tp.participantAId;
      entries[loserTp]?.rank = rank++;
    }
    // Les autres éliminés (huitièmes/quarts) sont classés ensuite par round d'élimination
    // décroissant (ordre non discriminant entre eux).
    final remaining = entries.values.where((e) => e.rank == 0).toList()
      ..sort((a, b) => b.gamesWon.compareTo(a.gamesWon));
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
    final relevant = matches.where(
      (m) => m.participantAId != null || m.participantBId != null,
    );
    return relevant.every((m) => m.status == MatchStatus.completed);
  }
}
