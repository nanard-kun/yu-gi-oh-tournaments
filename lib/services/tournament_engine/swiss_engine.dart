import 'package:uuid/uuid.dart';

import '../../models/enums.dart';
import '../../models/participant.dart';
import '../../models/standing_entry.dart';
import '../../models/tournament.dart';
import '../../models/tournament_match.dart';
import '../../utils/bracket_utils.dart';
import 'engine_result.dart';
import 'top_engine.dart';
import 'tournament_engine.dart';

/// Format "Classique Yu-Gi-Oh" : rounds suisses puis passage en Top (4/8/16...) selon effectif.
///
/// Règles :
/// - Un joueur ne rencontre chaque adversaire qu'une seule fois durant les rounds suisses.
/// - Les joueurs de même score (points) s'affrontent en priorité ; ajustement possible avec le
///   score le plus proche si aucun adversaire de même score n'est disponible.
/// - Les rounds suisses s'arrêtent dès qu'il reste 0 ou 1 joueur invaincu (0 défaite).
/// - On bascule alors en phase de Top, dont la taille est la plus grande puissance de 2
///   inférieure ou égale à l'effectif restant (3->2, 7->4, 15->8).
class SwissEngine implements TournamentEngine {
  final Uuid _uuid = const Uuid();
  final TopEngine _topEngine = TopEngine();

  @override
  List<TournamentMatch> generateInitialMatches(
    Tournament tournament,
    List<Participant> participants,
  ) {
    return _generateSwissRound(tournament, participants, [], roundNumber: 1);
  }

  /// Génère le round suisse suivant. À appeler une fois que tous les matchs du round
  /// courant sont terminés. Retourne une liste vide si la phase suisse doit s'arrêter
  /// (auquel cas appeler [startTopPhase]).
  List<TournamentMatch> generateNextSwissRound(
    Tournament tournament,
    List<Participant> participants,
    List<TournamentMatch> previousMatches,
    int nextRoundNumber,
  ) {
    return _generateSwissRound(
      tournament,
      participants,
      previousMatches,
      roundNumber: nextRoundNumber,
    );
  }

  /// Vrai si la phase suisse doit s'arrêter (0 ou 1 joueur encore invaincu).
  bool shouldEndSwissPhase(
    List<Participant> participants,
    List<TournamentMatch> matches,
  ) {
    final standings = _computeSwissStandings(participants, matches);
    final Set<String> droppedIds = {
      for (final p in participants)
        if (p.dropped) p.id,
    };
    // Un joueur ayant abandonné ne doit jamais être compté comme "encore invaincu",
    // même s'il n'a perdu aucun match avant son abandon.
    final undefeated = standings
        .where((s) => s.matchLosses == 0 && !droppedIds.contains(s.participantId))
        .length;
    return undefeated <= 1;
  }

  /// Construit la phase de Top à partir du classement suisse actuel.
  /// Retourne les nouveaux matchs à créer et les participants à mettre à jour (seed).
  EngineUpdateResult startTopPhase(
    Tournament tournament,
    List<Participant> allParticipants,
    List<TournamentMatch> swissMatches,
  ) {
    final standings = _computeSwissStandings(allParticipants, swissMatches);
    // Le nombre de joueurs qualifiés pour le Top se base sur l'effectif initial du
    // tournoi (inscriptions), pas sur le nombre de joueurs restants après abandons.
    final int topSize = BracketUtils.nextTopSizeFor(allParticipants.length);
    final Set<String> droppedIds = {
      for (final p in allParticipants)
        if (p.dropped) p.id,
    };
    // Les joueurs ayant abandonné ne sont jamais qualifiés pour le Top, même si leur
    // score suisse (figé au moment de l'abandon) l'aurait permis.
    final qualifiedStandings = standings
        .where((s) => !droppedIds.contains(s.participantId))
        .take(topSize)
        .toList();

    final Map<String, Participant> byId = {
      for (final p in allParticipants) p.id: p,
    };
    final List<Participant> qualifiedParticipants = [];
    final List<Participant> updatedParticipants = [];

    for (int i = 0; i < qualifiedStandings.length; i++) {
      final p = byId[qualifiedStandings[i].participantId]!;
      p.seed = i + 1; // seed 1 = meilleur classé
      qualifiedParticipants.add(p);
      updatedParticipants.add(p);
    }

    final int swissRoundsPlayed = swissMatches
        .map((m) => m.roundNumber)
        .fold<int>(0, (a, b) => a > b ? a : b);

    final topMatches = _topEngine.generateInitialMatches(
      tournament,
      qualifiedParticipants,
    );
    for (final m in topMatches) {
      m.roundNumber += swissRoundsPlayed;
      m.stageLabel = 'Top $topSize - ${m.stageLabel}';
    }

    tournament.swissTopStarted = true;

    return EngineUpdateResult(
      matchesToCreate: topMatches,
      participantsToUpdate: updatedParticipants,
      tournamentUpdate: tournament,
    );
  }

  List<TournamentMatch> _generateSwissRound(
    Tournament tournament,
    List<Participant> participants,
    List<TournamentMatch> previousMatches, {
    required int roundNumber,
  }) {
    // Historique des confrontations déjà jouées.
    final Set<String> playedPairs = {};
    for (final m in previousMatches) {
      if (m.participantAId != null && m.participantBId != null) {
        playedPairs.add(_pairKey(m.participantAId!, m.participantBId!));
      }
    }

    List<StandingEntry> standings;
    if (previousMatches.isEmpty) {
      // Round 1 : pas de score, on ordonne par seed (ou ordre d'inscription).
      standings = participants
          .map((p) => StandingEntry(participantId: p.id))
          .toList();
    } else {
      // Le calcul du classement se base sur l'historique complet (y compris les victoires
      // par forfait face à des joueurs ayant abandonné), afin que les vainqueurs de ces
      // forfaits gardent le crédit de leurs points pour le pairing suivant.
      standings = _computeSwissStandings(participants, previousMatches);
    }

    // Joueurs ayant abandonné : exclus de tout pairing futur, mais leur historique de
    // score reste utilisé ci-dessus pour ne pas fausser le classement de leurs adversaires.
    final Set<String> droppedIds = {
      for (final p in participants)
        if (p.dropped) p.id,
    };

    // Liste ordonnée par score déjà décroissant (roundRobinStandings trie déjà par points).
    final List<String> order = standings
        .map((s) => s.participantId)
        .where((id) => !droppedIds.contains(id))
        .toList();
    final List<String> unpaired = List.of(order);
    final List<List<String>> pairs = [];

    // Joueurs ayant déjà bénéficié d'une exemption (bye) lors d'un round précédent :
    // un même joueur ne peut être exempté qu'une seule fois sur tout le tournoi.
    final Set<String> alreadyExempted = {
      for (final m in previousMatches)
        if (m.participantBId == null && m.participantAId != null)
          m.participantAId!,
    };

    // Si nombre impair de joueurs : on désigne explicitement l'exempté (bye) parmi les
    // joueurs au score le plus bas (fin de la liste triée par score), en excluant ceux
    // ayant déjà été exemptés une fois. Il gagne son match 2-0 (cf génération du match ci-dessous).
    if (unpaired.length.isOdd) {
      int byeIndex = -1;
      for (int i = unpaired.length - 1; i >= 0; i--) {
        if (!alreadyExempted.contains(unpaired[i])) {
          byeIndex = i;
          break;
        }
      }
      // Si tous les joueurs restants ont déjà été exemptés une fois (cas limite), on reprend
      // le joueur le plus bas au classement.
      if (byeIndex == -1) byeIndex = unpaired.length - 1;
      final byeParticipant = unpaired.removeAt(byeIndex);
      pairs.add([byeParticipant]);
    }

    // Deuxième passe : pairing glouton en respectant l'ordre de score, sans rematch.
    // Sous-appareillage : un joueur peut rencontrer un adversaire moins bien classé si
    // aucun adversaire de même score n'est disponible sans rematch. Sur-appareillage :
    // à défaut, l'adversaire le plus proche au score (même mieux classé) est accepté.
    while (unpaired.isNotEmpty) {
      final String current = unpaired.removeAt(0);
      int opponentIndex = -1;
      for (int i = 0; i < unpaired.length; i++) {
        if (!playedPairs.contains(_pairKey(current, unpaired[i]))) {
          opponentIndex = i;
          break;
        }
      }
      if (opponentIndex == -1) {
        // Aucun adversaire inédit trouvé : on accepte un rematch avec le plus proche au score.
        opponentIndex = 0;
        pairs.add([current, unpaired.removeAt(opponentIndex)]);
      } else {
        pairs.add([current, unpaired.removeAt(opponentIndex)]);
      }
    }

    final List<TournamentMatch> matches = [];
    int position = 0;
    for (final pair in pairs) {
      final String aId = pair[0];
      final String? bId = pair.length > 1 ? pair[1] : null;
      matches.add(
        TournamentMatch(
          id: _uuid.v4(),
          tournamentId: tournament.id,
          roundNumber: roundNumber,
          stageLabel: 'Round Suisse $roundNumber',
          bracketSlot: BracketSlot.group,
          position: position++,
          participantAId: aId,
          participantBId: bId,
          bestOf: tournament.bestOf,
          // Bye : victoire automatique.
          status: bId == null ? MatchStatus.completed : MatchStatus.pending,
          winnerParticipantId: bId == null ? aId : null,
          gamesWonA: bId == null ? tournament.bestOf.gamesToWin : 0,
          completedAt: bId == null ? DateTime.now() : null,
        ),
      );
    }

    return matches;
  }

  String _pairKey(String a, String b) {
    final list = [a, b]..sort();
    return '${list[0]}_${list[1]}';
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
    // Si le tournoi est déjà passé en phase de Top, déléguer au moteur Top.
    if (tournament.swissTopStarted && match.bracketSlot != BracketSlot.group) {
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
    if (tournament.swissTopStarted) {
      final topMatches = matches
          .where((m) => m.bracketSlot != BracketSlot.group)
          .toList();
      return _topEngine.computeStandings(tournament, participants, topMatches);
    }
    return _computeSwissStandings(participants, matches);
  }

  @override
  bool isTournamentComplete(
    Tournament tournament,
    List<TournamentMatch> matches,
  ) {
    if (!tournament.swissTopStarted) return false;
    final topMatches = matches
        .where((m) => m.bracketSlot != BracketSlot.group)
        .toList();
    if (topMatches.isEmpty) return false;
    return _topEngine.isTournamentComplete(tournament, topMatches);
  }

  /// Classement de la phase suisse uniquement (sans phase finale Top),
  /// avec critères de départage + note explicative par joueur.
  static List<StandingEntry> computeSwissRoundsStandings(
    List<Participant> participants,
    List<TournamentMatch> matches,
  ) {
    return _computeSwissStandingsInternal(participants, matches);
  }

  List<StandingEntry> _computeSwissStandings(
    List<Participant> participants,
    List<TournamentMatch> matches,
  ) {
    return _computeSwissStandingsInternal(participants, matches);
  }

  static List<StandingEntry> _computeSwissStandingsInternal(
    List<Participant> participants,
    List<TournamentMatch> matches,
  ) {
    final Map<String, StandingEntry> entries = {
      for (final p in participants) p.id: StandingEntry(participantId: p.id),
    };
    final Map<String, int> byeWins = {for (final p in participants) p.id: 0};
    final Map<String, List<String>> opponents = {
      for (final p in participants) p.id: <String>[],
    };
    final Map<String, int> seedById = {
      for (final p in participants) p.id: p.seed ?? 9999,
    };

    for (final m in matches) {
      if (m.status != MatchStatus.completed) continue;
      final aId = m.participantAId;
      final bId = m.participantBId;
      if (aId == null) continue;

      final a = entries[aId];
      if (a == null) continue;

      if (bId == null) {
        // Exempt : compte comme victoire, mais reste un départage moins fort.
        a.matchWins++;
        a.points += TournamentMatch.pointsWin;
        a.gamesWon += m.gamesWonA;
        a.gamesLost += m.gamesWonB;
        byeWins[aId] = (byeWins[aId] ?? 0) + 1;
        continue;
      }

      final b = entries[bId];
      if (b == null) continue;

      a.gamesWon += m.gamesWonA;
      a.gamesLost += m.gamesWonB;
      b.gamesWon += m.gamesWonB;
      b.gamesLost += m.gamesWonA;
      opponents[aId]!.add(bId);
      opponents[bId]!.add(aId);

      if (m.isDraw) {
        a.matchDraws++;
        b.matchDraws++;
        a.points += TournamentMatch.pointsDraw;
        b.points += TournamentMatch.pointsDraw;
      } else if (m.winnerParticipantId == aId) {
        a.matchWins++;
        b.matchLosses++;
        a.points += TournamentMatch.pointsWin;
      } else if (m.winnerParticipantId == bId) {
        b.matchWins++;
        a.matchLosses++;
        b.points += TournamentMatch.pointsWin;
      }
    }

    int buchholzFor(String id) {
      return opponents[id]!.fold<int>(
        0,
        (sum, oppId) => sum + (entries[oppId]?.points ?? 0),
      );
    }

    int headToHeadCompare(String aId, String bId) {
      int aPoints = 0;
      int bPoints = 0;
      for (final m in matches) {
        if (m.status != MatchStatus.completed) continue;
        final isDirect =
            (m.participantAId == aId && m.participantBId == bId) ||
            (m.participantAId == bId && m.participantBId == aId);
        if (!isDirect) continue;
        if (m.isDraw) {
          aPoints += TournamentMatch.pointsDraw;
          bPoints += TournamentMatch.pointsDraw;
        } else if (m.winnerParticipantId == aId) {
          aPoints += TournamentMatch.pointsWin;
        } else if (m.winnerParticipantId == bId) {
          bPoints += TournamentMatch.pointsWin;
        }
      }
      return bPoints.compareTo(aPoints);
    }

    final list = entries.values.toList();
    list.sort((a, b) {
      if (b.points != a.points) return b.points.compareTo(a.points);

      final buchholzA = buchholzFor(a.participantId);
      final buchholzB = buchholzFor(b.participantId);
      if (buchholzB != buchholzA) return buchholzB.compareTo(buchholzA);

      final byesA = byeWins[a.participantId] ?? 0;
      final byesB = byeWins[b.participantId] ?? 0;
      if (byesA != byesB) return byesA.compareTo(byesB);

      if (b.gamesDiff != a.gamesDiff) return b.gamesDiff.compareTo(a.gamesDiff);
      if (b.gamesWon != a.gamesWon) return b.gamesWon.compareTo(a.gamesWon);

      final headToHead = headToHeadCompare(a.participantId, b.participantId);
      if (headToHead != 0) return headToHead;

      return (seedById[a.participantId] ?? 9999).compareTo(
        seedById[b.participantId] ?? 9999,
      );
    });

    for (int i = 0; i < list.length; i++) {
      list[i].rank = i + 1;
    }

    final tiedByPoints = <int, List<StandingEntry>>{};
    for (final s in list) {
      tiedByPoints.putIfAbsent(s.points, () => []).add(s);
    }
    for (final group in tiedByPoints.values) {
      if (group.length <= 1) {
        final s = group.first;
        s.note = 'Departage: points (${s.points})';
        continue;
      }
      for (final s in group) {
        final bh = buchholzFor(s.participantId);
        final byes = byeWins[s.participantId] ?? 0;
        s.note =
            'Departage: BH=$bh • EX=$byes • Diff=${s.gamesDiff} • G=${s.gamesWon}';
      }
    }

    return list;
  }
}
