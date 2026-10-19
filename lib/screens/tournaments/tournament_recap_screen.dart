import 'package:collection/collection.dart';
import 'package:flutter/material.dart';

import '../../models/enums.dart';
import '../../models/participant.dart';
import '../../models/player.dart';
import '../../models/standing_entry.dart';
import '../../models/tournament.dart';
import '../../models/tournament_match.dart';
import '../../services/tournament_engine/tournament_engine.dart';
import '../../services/tournament_engine/swiss_engine.dart';
import '../../widgets/bracket_diagram.dart';

/// Écran de récapitulatif visuel d'un tournoi, consultable à tout moment (pendant ou
/// après le tournoi). Le rendu dépend du format :
/// - Ligue / Poule : tableau croisé des rencontres (matrice joueur x joueur).
/// - Top : arbre d'élimination directe vertical (pyramide), petite finale sur le côté.
/// - Bracket : arbre horizontal main bracket + looser bracket + grande finale.
/// - Suisse : tableau joueur x round.
/// - Montée/Descente : tableau table x round avec sous-colonnes joueurA/scoreA/scoreB/joueurB.
class TournamentRecapScreen extends StatelessWidget {
  final Tournament tournament;
  final List<Participant> participants;
  final List<TournamentMatch> matches;
  final Map<String, Player> playersById;

  const TournamentRecapScreen({
    super.key,
    required this.tournament,
    required this.participants,
    required this.matches,
    required this.playersById,
  });

  String _pseudo(String? participantId, {bool isLeaf = false}) {
    if (participantId == null) return isLeaf ? 'BYE' : '—';
    final p = participants.firstWhereOrNull((x) => x.id == participantId);
    if (p == null) return '???';
    return playersById[p.playerId]?.pseudo ?? '???';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Récapitulatif - ${tournament.name}')),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    switch (tournament.format) {
      case TournamentFormat.ligue:
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: LigueMatrix(
            participants: participants,
            matches: matches,
            pseudoOf: (id) => _pseudo(id),
          ),
        );
      case TournamentFormat.swiss:
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Rounds suisses',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              SwissMatrix(
                participants: participants,
                matches: matches
                    .where((m) => m.bracketSlot == BracketSlot.group)
                    .toList(),
                standings: SwissEngine.computeSwissRoundsStandings(
                  participants,
                  matches
                      .where((m) => m.bracketSlot == BracketSlot.group)
                      .toList(),
                ),
                pseudoOf: (id) => _pseudo(id),
              ),
              if (tournament.swissTopStarted) ...[
                const SizedBox(height: 32),
                Text(
                  'Phase finale (Top)',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                _buildTopSection(
                  context,
                  matches
                      .where((m) => m.bracketSlot != BracketSlot.group)
                      .toList(),
                ),
              ],
            ],
          ),
        );
      case TournamentFormat.ladder:
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: LadderTable(matches: matches, pseudoOf: (id) => _pseudo(id)),
        );
      case TournamentFormat.top:
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: _buildTopSection(context, matches),
        );
      case TournamentFormat.bracket:
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: _buildDoubleBracketSection(context, matches),
        );
      case TournamentFormat.worldCup:
        return _buildPouleBody(context);
    }
  }

  Widget _buildPouleBody(BuildContext context) {
    final groupMatches = matches
        .where((m) => m.bracketSlot == BracketSlot.group)
        .toList();
    final finalMatches = matches
        .where((m) => m.bracketSlot != BracketSlot.group)
        .toList();
    final groupNumbers = <int>{
      ...participants.map((p) => p.groupNumber).whereType<int>(),
      ...groupMatches.map((m) => m.groupNumber).whereType<int>(),
    }.toList()..sort();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final g in groupNumbers) ...[
            Text(
              'Poule ${String.fromCharCode(64 + g)}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            LigueMatrix(
              participants: participants
                  .where((p) => p.groupNumber == g)
                  .toList(),
              matches: groupMatches.where((m) => m.groupNumber == g).toList(),
              pseudoOf: (id) => _pseudo(id),
            ),
            const SizedBox(height: 24),
          ],
          if (finalMatches.isNotEmpty) ...[
            Text(
              'Phase finale (Top)',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            _buildTopSection(context, finalMatches),
          ] else
            const Text(
              'La phase finale apparaîtra une fois toutes les poules terminées.',
            ),
        ],
      ),
    );
  }

  Widget _buildTopSection(
    BuildContext context,
    List<TournamentMatch> topMatches,
  ) {
    final mainMatches = topMatches
        .where((m) => m.bracketSlot == BracketSlot.mainBracket)
        .toList();
    if (mainMatches.isEmpty) return const Text('Aucune rencontre à afficher.');
    final byRound = groupBy(mainMatches, (m) => m.roundNumber);
    final roundKeys = byRound.keys.toList()..sort();
    final rounds = <List<TopBracketNode>>[];
    for (int i = 0; i < roundKeys.length; i++) {
      final ms = byRound[roundKeys[i]]!
        ..sort((a, b) => a.position.compareTo(b.position));
      rounds.add(ms.map((m) => _topNodeFromMatch(m, isLeaf: i == 0)).toList());
    }

    final thirdPlace = topMatches
        .where((m) => m.bracketSlot == BracketSlot.thirdPlace)
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TopEliminationTree(rounds: rounds),
        if (thirdPlace != null) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Petite finale',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  SizedBox(
                    width: 220,
                    height: 130,
                    child: TopEliminationTree(
                      rounds: [
                        [_topNodeFromMatch(thirdPlace, isLeaf: true)],
                      ],
                      playerSpacing: 70,
                      levelHeight: 60,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// "Round x/y" : où en est-on dans les rounds d'une section (main bracket / looser bracket).
  String _roundProgressLabel(List<TournamentMatch> sectionMatches) {
    if (sectionMatches.isEmpty) return '';
    final rounds = sectionMatches.map((m) => m.roundNumber).toSet().toList()
      ..sort();
    int currentIdx = rounds.indexWhere(
      (r) => sectionMatches
          .where((m) => m.roundNumber == r)
          .any((m) => m.status != MatchStatus.completed),
    );
    if (currentIdx == -1) currentIdx = rounds.length - 1;
    return 'Round ${currentIdx + 1}/${rounds.length}';
  }

  Widget _buildDoubleBracketSection(
    BuildContext context,
    List<TournamentMatch> allMatches,
  ) {
    final mainMatches = allMatches
        .where((m) => m.bracketSlot == BracketSlot.mainBracket)
        .toList();
    final looserMatches = allMatches
        .where((m) => m.bracketSlot == BracketSlot.looserBracket)
        .toList();
    final grandFinal = allMatches
        .where((m) => m.bracketSlot == BracketSlot.grandFinal)
        .firstOrNull;
    final grandFinalReset = allMatches
        .where((m) => m.bracketSlot == BracketSlot.grandFinalReset)
        .firstOrNull;

    List<List<BracketNode>> buildRounds(List<TournamentMatch> ms) {
      if (ms.isEmpty) return [];
      final byRound = groupBy(ms, (m) => m.roundNumber);
      final keys = byRound.keys.toList()..sort();
      final rounds = <List<BracketNode>>[];
      for (int i = 0; i < keys.length; i++) {
        final round = byRound[keys[i]]!
          ..sort((a, b) => a.position.compareTo(b.position));
        rounds.add(
          round.map((m) => _nodeFromMatch(m, isLeaf: i == 0)).toList(),
        );
      }
      return rounds;
    }

    final mainRounds = buildRounds(mainMatches);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Le Looser Bracket (main bracket et looser bracket sont vraiment indépendants) :
        // affiché avant le Main Bracket, uniquement s'il contient des rencontres, avec son
        // propre décompte de rounds (généralement différent de celui du main bracket).
        if (looserMatches.isNotEmpty) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Looser Bracket (tournoi sous-marin)',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(width: 8),
              Text(
                '(${_roundProgressLabel(looserMatches)})',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
          _buildLooserBracketColumns(context, looserMatches),
          const SizedBox(height: 24),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('Main Bracket', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(width: 8),
            Text(
              '(${_roundProgressLabel(mainMatches)})',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 220,
          width: (mainRounds.length + 1) * 130.0,
          child: BracketDiagram(
            rounds: mainRounds,
            vertical: false,
            roundSpacing: 130,
          ),
        ),
        const SizedBox(height: 24),
        Text('Grande Finale', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Row(
          children: [
            if (grandFinal != null)
              SizedBox(
                width: 200,
                child: _MiniMatchCard(
                  node: _nodeFromMatch(grandFinal, isLeaf: true),
                ),
              ),
            if (grandFinalReset != null &&
                (grandFinalReset.participantAId != null ||
                    grandFinalReset.participantBId != null)) ...[
              const SizedBox(width: 16),
              const Icon(Icons.arrow_forward),
              const SizedBox(width: 16),
              SizedBox(
                width: 200,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Reset (le looser bracket a égalisé)',
                      style: TextStyle(fontSize: 11),
                    ),
                    _MiniMatchCard(
                      node: _nodeFromMatch(grandFinalReset, isLeaf: true),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildLooserBracketColumns(
    BuildContext context,
    List<TournamentMatch> looserMatches,
  ) {
    final byRound = groupBy(looserMatches, (m) => m.roundNumber);
    final roundKeys = byRound.keys.toList()..sort();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final r in roundKeys)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: SizedBox(
                width: 170,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Round $r',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    ...(byRound[r]!
                          ..sort((a, b) => a.position.compareTo(b.position)))
                        .map(
                          (m) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _MiniMatchCard(
                              node: _nodeFromMatch(m, isLeaf: false),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  BracketNode _nodeFromMatch(TournamentMatch m, {required bool isLeaf}) {
    final completed = m.status == MatchStatus.completed;
    final aIsWinner = completed && m.winnerParticipantId != null
        ? m.winnerParticipantId == m.participantAId
        : null;
    return BracketNode(
      labelA: _pseudo(m.participantAId, isLeaf: isLeaf),
      labelB: _pseudo(m.participantBId, isLeaf: isLeaf),
      scoreA: completed ? m.gamesWonA : null,
      scoreB: completed ? m.gamesWonB : null,
      completed: completed,
      aIsWinner: aIsWinner,
    );
  }

  String? _pseudoOrNull(String? participantId) {
    if (participantId == null) return null;
    final p = participants.firstWhereOrNull((x) => x.id == participantId);
    if (p == null) return '???';
    return playersById[p.playerId]?.pseudo ?? '???';
  }

  /// Construit un [TopBracketNode] pour le rendu "traits" du format Top : pas de
  /// nom/score factice pour un bye, les noms ne sont conservés qu'au niveau des
  /// feuilles (round 0).
  TopBracketNode _topNodeFromMatch(TournamentMatch m, {required bool isLeaf}) {
    final completed = m.status == MatchStatus.completed;
    final aIsWinner = completed && m.winnerParticipantId != null
        ? m.winnerParticipantId == m.participantAId
        : null;
    final isBye = m.isBye;
    return TopBracketNode(
      nameA: isLeaf ? _pseudoOrNull(m.participantAId) : null,
      nameB: isLeaf ? _pseudoOrNull(m.participantBId) : null,
      scoreA: completed && !isBye ? m.gamesWonA : null,
      scoreB: completed && !isBye ? m.gamesWonB : null,
      completed: completed,
      aIsWinner: aIsWinner,
      isBye: isBye,
    );
  }
}

class _MiniMatchCard extends StatelessWidget {
  final BracketNode node;
  const _MiniMatchCard({required this.node});

  @override
  Widget build(BuildContext context) {
    Color? colorFor(bool? isWinnerSide) {
      if (!node.completed) return null;
      return isWinnerSide == true ? Colors.green.shade700 : Colors.red.shade700;
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    node.labelA,
                    style: TextStyle(color: colorFor(node.aIsWinner == true)),
                  ),
                ),
                if (node.scoreA != null)
                  Text(
                    '${node.scoreA}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: colorFor(node.aIsWinner == true),
                    ),
                  ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    node.labelB,
                    style: TextStyle(color: colorFor(node.aIsWinner == false)),
                  ),
                ),
                if (node.scoreB != null)
                  Text(
                    '${node.scoreB}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: colorFor(node.aIsWinner == false),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Matrice des rencontres (format Ligue / chaque poule du format Poule) : joueurs en
/// ligne et en colonne. La cellule (ligne=A, colonne=B) affiche le score de A contre B,
/// en vert si A a gagné, en rouge si A a perdu, en bleu en cas de nul. La diagonale
/// (un joueur contre lui-même) est grisée. Une colonne finale affiche le classement
/// temporaire (V/N/D).
class LigueMatrix extends StatelessWidget {
  final List<Participant> participants;
  final List<TournamentMatch> matches;
  final String Function(String? participantId) pseudoOf;

  const LigueMatrix({
    super.key,
    required this.participants,
    required this.matches,
    required this.pseudoOf,
  });

  @override
  Widget build(BuildContext context) {
    if (participants.length < 2)
      return const Text('Pas assez de participants.');
    final standings = EngineCommon.roundRobinStandings(participants, matches);
    final standingByParticipant = {
      for (final s in standings) s.participantId: s,
    };

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        border: TableBorder.all(color: Theme.of(context).dividerColor),
        defaultColumnWidth: const FixedColumnWidth(90),
        children: [
          TableRow(
            children: [
              _headerCell(context, ''),
              for (final p in participants)
                _headerCell(context, pseudoOf(p.id)),
              _headerCell(context, 'Classement'),
            ],
          ),
          for (final rowP in participants)
            TableRow(
              children: [
                _headerCell(context, pseudoOf(rowP.id)),
                for (final colP in participants)
                  _matchCell(context, rowP, colP),
                _standingCell(context, standingByParticipant[rowP.id]),
              ],
            ),
        ],
      ),
    );
  }

  Widget _headerCell(BuildContext context, String text) => Container(
    padding: const EdgeInsets.all(8),
    alignment: Alignment.center,
    child: Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.bold),
      textAlign: TextAlign.center,
    ),
  );

  Widget _matchCell(BuildContext context, Participant rowP, Participant colP) {
    if (rowP.id == colP.id) {
      return Container(color: Colors.grey.shade400, height: 44);
    }
    final relevant = matches
        .where(
          (m) =>
              m.status == MatchStatus.completed &&
              ((m.participantAId == rowP.id && m.participantBId == colP.id) ||
                  (m.participantAId == colP.id && m.participantBId == rowP.id)),
        )
        .toList();
    if (relevant.isEmpty) {
      return Container(
        height: 44,
        alignment: Alignment.center,
        child: const Text('-'),
      );
    }
    final scores = relevant.map((m) {
      final rowIsA = m.participantAId == rowP.id;
      final scoreRow = rowIsA ? m.gamesWonA : m.gamesWonB;
      final scoreCol = rowIsA ? m.gamesWonB : m.gamesWonA;
      Color color;
      if (m.isDraw) {
        color = Colors.blue.shade200;
      } else if (m.winnerParticipantId == rowP.id) {
        color = Colors.green.shade300;
      } else {
        color = Colors.red.shade300;
      }
      return MapEntry('$scoreRow-$scoreCol', color);
    }).toList();

    return Container(
      color: scores.first.value,
      height: 44,
      alignment: Alignment.center,
      child: Text(
        scores.map((e) => e.key).join(' / '),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _standingCell(BuildContext context, StandingEntry? s) {
    if (s == null) return const SizedBox();
    return Container(
      padding: const EdgeInsets.all(6),
      alignment: Alignment.center,
      child: Text(
        '#${s.rank} • ${s.points} pts\n${s.matchWins}V ${s.matchDraws}N ${s.matchLosses}D',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12),
      ),
    );
  }
}

/// Matrice des rounds suisses : joueurs en ligne, rounds en colonne. Chaque cellule
/// affiche le score de la manche, coloré en vert (victoire), rouge (défaite) ou bleu
/// (nul) ; une exemption (bye) est affichée en gris avec la mention "EXEMPT".
class SwissMatrix extends StatelessWidget {
  final List<Participant> participants;
  final List<TournamentMatch> matches;
  final List<StandingEntry> standings;
  final String Function(String? participantId) pseudoOf;

  const SwissMatrix({
    super.key,
    required this.participants,
    required this.matches,
    required this.standings,
    required this.pseudoOf,
  });

  @override
  Widget build(BuildContext context) {
    if (matches.isEmpty) return const Text('Aucun round joué pour le moment.');
    final rounds = matches.map((m) => m.roundNumber).toSet().toList()..sort();
    final standingsByParticipant = {
      for (final s in standings) s.participantId: s,
    };

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        border: TableBorder.all(color: Theme.of(context).dividerColor),
        defaultColumnWidth: const FixedColumnWidth(110),
        children: [
          TableRow(
            children: [
              _headerCell(context, 'Joueur'),
              for (final r in rounds) _headerCell(context, 'Round $r'),
              _headerCell(context, 'Classement'),
            ],
          ),
          for (final p in participants)
            TableRow(
              children: [
                _headerCell(context, pseudoOf(p.id)),
                for (final r in rounds) _cellFor(context, p, r),
                _standingCell(context, standingsByParticipant[p.id]),
              ],
            ),
        ],
      ),
    );
  }

  Widget _headerCell(BuildContext context, String text) => Container(
    padding: const EdgeInsets.all(8),
    alignment: Alignment.center,
    child: Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.bold),
      textAlign: TextAlign.center,
    ),
  );

  Widget _cellFor(BuildContext context, Participant p, int round) {
    final match = matches.firstWhereOrNull(
      (m) =>
          m.roundNumber == round &&
          (m.participantAId == p.id || m.participantBId == p.id),
    );
    if (match == null) {
      return Container(
        height: 40,
        alignment: Alignment.center,
        child: const Text('-'),
      );
    }
    if (match.participantBId == null || match.participantAId == null) {
      return Container(
        color: Colors.grey.shade400,
        height: 40,
        alignment: Alignment.center,
        child: const Text('EXEMPT', style: TextStyle(fontSize: 11)),
      );
    }
    if (match.status != MatchStatus.completed) {
      return Container(
        height: 40,
        alignment: Alignment.center,
        child: const Text('À jouer'),
      );
    }
    final isA = match.participantAId == p.id;
    final myScore = isA ? match.gamesWonA : match.gamesWonB;
    final oppScore = isA ? match.gamesWonB : match.gamesWonA;
    Color color;
    if (match.isDraw) {
      color = Colors.blue.shade200;
    } else if (match.winnerParticipantId == p.id) {
      color = Colors.green.shade300;
    } else {
      color = Colors.red.shade300;
    }
    return Container(
      color: color,
      height: 40,
      alignment: Alignment.center,
      child: Text('$myScore-$oppScore'),
    );
  }

  Widget _standingCell(BuildContext context, StandingEntry? s) {
    if (s == null) return const SizedBox();
    return Container(
      padding: const EdgeInsets.all(6),
      alignment: Alignment.center,
      child: Text(
        '#${s.rank} • ${s.points} pts',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Tableau du format Montée/Descente : tables en ligne (table 1 en haut), rounds en
/// colonne, avec sous-colonnes Joueur A / Score A / Score B / Joueur B. Le joueur et
/// son score sont colorés (vert/rouge) une fois le résultat saisi.
class LadderTable extends StatelessWidget {
  final List<TournamentMatch> matches;
  final String Function(String? participantId) pseudoOf;

  const LadderTable({super.key, required this.matches, required this.pseudoOf});

  @override
  Widget build(BuildContext context) {
    if (matches.isEmpty) return const Text('Aucune donnée disponible.');
    final rounds = matches.map((m) => m.roundNumber).toSet().toList()..sort();
    final tables = matches.map((m) => m.tableNumber ?? 0).toSet().toList()
      ..sort();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox(
                width: 90,
                child: Text(
                  'Table',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              for (final r in rounds)
                SizedBox(
                  width: 340,
                  child: Text(
                    'Round $r',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
          const Divider(),
          for (final t in tables)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 90,
                    child: Text(
                      'Table $t',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  for (final r in rounds) _roundCell(context, t, r),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _roundCell(BuildContext context, int table, int round) {
    final match = matches.firstWhereOrNull(
      (m) => m.roundNumber == round && (m.tableNumber ?? 0) == table,
    );
    if (match == null) {
      return const SizedBox(width: 340, child: Text('-'));
    }
    final completed = match.status == MatchStatus.completed;
    final aWins =
        completed && match.winnerParticipantId == match.participantAId;
    final bWins =
        completed && match.winnerParticipantId == match.participantBId;
    Color? colorA = completed
        ? (aWins ? Colors.green.shade300 : Colors.red.shade300)
        : null;
    Color? colorB = completed
        ? (bWins ? Colors.green.shade300 : Colors.red.shade300)
        : null;

    Widget sub(String text, Color? color) => Container(
      width: 85,
      height: 36,
      alignment: Alignment.center,
      color: color,
      child: Text(
        text,
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
      ),
    );

    return SizedBox(
      width: 340,
      child: Row(
        children: [
          sub(pseudoOf(match.participantAId), colorA),
          sub(completed ? '${match.gamesWonA}' : '-', colorA),
          sub(completed ? '${match.gamesWonB}' : '-', colorB),
          sub(pseudoOf(match.participantBId), colorB),
        ],
      ),
    );
  }
}
