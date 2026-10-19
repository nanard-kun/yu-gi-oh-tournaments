import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/deck.dart';
import '../../models/enums.dart';
import '../../models/participant.dart';
import '../../models/player.dart';
import '../../models/standing_entry.dart';
import '../../models/tournament.dart';
import '../../models/tournament_match.dart';
import '../../providers/player_provider.dart';
import '../../providers/tournament_provider.dart';
import '../../services/tournament_engine/swiss_engine.dart';
import '../../services/tournament_engine/tournament_engine.dart';
import '../players/deck_form_screen.dart';
import '../../widgets/tournament_timer_bar.dart';
import '../life_points_screen.dart';
import 'tournament_recap_screen.dart';

/// Écran de détail d'un tournoi : matchs par round + classement, quel que soit le format.
class TournamentDetailScreen extends StatefulWidget {
  final String tournamentId;
  final String? focusMatchId;
  const TournamentDetailScreen({
    super.key,
    required this.tournamentId,
    this.focusMatchId,
  });

  @override
  State<TournamentDetailScreen> createState() => _TournamentDetailScreenState();
}

class _TournamentDetailScreenState extends State<TournamentDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Tournament? _tournament;
  List<Participant> _participants = [];
  List<TournamentMatch> _matches = [];
  List<StandingEntry> _standings = [];
  Map<String, Player> _playersById = {};
  bool _loading = true;

  /// Round suisse sélectionné pour affichage du classement figé de ce round.
  /// `null` = classement actuel (top en cours si démarré, sinon dernier round suisse).
  int? _selectedSwissRoundView;

  /// Identifiants des participants dont la ligne de classement est actuellement dépliée
  /// (détail victoires/nuls/défaites/manches/départage visible).
  final Set<String> _expandedStandingIds = {};

  /// Vrai si la note explicative des sigles de départage (BH/EX/Diff/G) est dépliée.
  bool _legendExpanded = false;

  /// Le timer est optionnel : masqué par défaut, affichable via l'action de l'AppBar.
  bool _showTimer = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final provider = context.read<TournamentProvider>();
    final playerProvider = context.read<PlayerProvider>();
    if (playerProvider.players.isEmpty) await playerProvider.loadPlayers();

    final tournaments = await provider.service.getAllTournaments();
    final tournament = tournaments.firstWhereOrNull(
      (t) => t.id == widget.tournamentId,
    );
    if (tournament == null) {
      setState(() => _loading = false);
      return;
    }
    final participants = await provider.getParticipants(tournament.id);
    final matches = await provider.getMatches(tournament.id);
    final standings = await provider.getStandings(tournament);

    setState(() {
      _tournament = tournament;
      _participants = participants;
      _matches = matches;
      _standings = standings;
      _playersById = {for (final p in playerProvider.players) p.id: p};
      _loading = false;
    });
  }

  String _playerLabel(String? participantId) {
    if (participantId == null) return 'BYE';
    final participant = _participants.firstWhereOrNull(
      (p) => p.id == participantId,
    );
    if (participant == null) return '???';
    final player = _playersById[participant.playerId];
    return player?.pseudo ?? '???';
  }

  String _deckLabel(Participant participant) {
    final player = _playersById[participant.playerId];
    if (participant.deckId != null && player != null) {
      final deck = player.decks.firstWhereOrNull(
        (d) => d.id == participant.deckId,
      );
      if (deck != null) {
        final arch = deck.archetype.trim().isEmpty
            ? 'Sans archétype'
            : deck.archetype;
        return '${deck.name} • $arch';
      }
    }
    if ((participant.adHocDeckName ?? '').trim().isNotEmpty) {
      return participant.adHocDeckName!.trim();
    }
    return 'Deck non renseigné';
  }

  Future<void> _setParticipantDeck(
    Participant participant,
    String? deckId,
  ) async {
    await context.read<TournamentProvider>().updateParticipantDeck(
      participant: participant,
      deckId: deckId,
    );
    await _load();
  }

  Future<void> _createDeckForParticipant(Participant participant) async {
    final player = _playersById[participant.playerId];
    if (player == null) return;
    final result = await Navigator.of(context).push<DeckFormResult>(
      MaterialPageRoute(builder: (_) => DeckFormScreen(playerId: player.id)),
    );
    if (result == null || !mounted) return;
    final deck = await context.read<PlayerProvider>().createDeck(
      playerId: player.id,
      name: result.name,
      era: result.era,
      archetype: result.archetype,
      photoPath: result.photoPath,
    );
    await _setParticipantDeck(participant, deck.id);
  }

  Future<void> _editDeckForParticipant(Participant participant) async {
    final player = _playersById[participant.playerId];
    if (player == null || participant.deckId == null) return;
    final deck = player.decks.firstWhereOrNull(
      (d) => d.id == participant.deckId,
    );
    if (deck == null) return;
    final result = await Navigator.of(context).push<DeckFormResult>(
      MaterialPageRoute(
        builder: (_) => DeckFormScreen(playerId: player.id, existingDeck: deck),
      ),
    );
    if (result == null || !mounted) return;
    await context.read<PlayerProvider>().updateDeck(
      deck.copyWith(
        name: result.name,
        era: result.era,
        archetype: result.archetype,
        photoPath: result.photoPath,
      ),
    );
    await _load();
  }

  /// Titre affiché pour un match : juste le nom du joueur exempté s'il s'agit d'un bye
  /// (pas de "X vs BYE" / "BYE vs X"), sinon "A vs B".
  String _matchTitle(TournamentMatch m) {
    final hasA = m.participantAId != null;
    final hasB = m.participantBId != null;
    String title;
    if (hasA && hasB) {
      title =
          '${_playerLabel(m.participantAId)} vs ${_playerLabel(m.participantBId)}';
    } else {
      title = _playerLabel(hasA ? m.participantAId : m.participantBId);
    }
    if (m.tableNumber != null) {
      title = 'Table ${m.tableNumber} : $title';
    }
    return title;
  }

  /// Sous-titre affiché sous le match : score, ou statut en attente.
  String _matchSubtitle(TournamentMatch m) {
    if (m.status != MatchStatus.completed) return 'À jouer';
    final hasA = m.participantAId != null;
    final hasB = m.participantBId != null;
    if (!hasA || !hasB) {
      // Bye : victoire automatique du joueur exempté.
      final winnerName = _playerLabel(m.winnerParticipantId);
      final gamesToWin = m.bestOf.gamesToWin;
      return 'Victoire (exempt) $gamesToWin-0 : $winnerName';
    }
    if (m.isDraw) return 'Match nul ${m.gamesWonA}-${m.gamesWonB}';
    return '${m.gamesWonA} - ${m.gamesWonB} (vainqueur: ${_playerLabel(m.winnerParticipantId)})';
  }

  /// Libellé d'en-tête pour un groupe de matchs d'un même round : le stageLabel commun
  /// s'il est partagé par tous les matchs du round, sinon un libellé générique "Round N"
  /// (utile quand plusieurs tables/poules différentes partagent le même numéro de round).
  String _roundHeaderLabel(int round, List<TournamentMatch> roundMatches) {
    final labels = roundMatches.map((m) => m.stageLabel).toSet();
    if (labels.length == 1) return labels.first;
    return 'Round $round';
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

  /// Construit la liste de widgets (en-tête de round + cartes de match) pour un ensemble
  /// de matchs, groupés et triés par roundNumber.
  List<Widget> _buildRoundGroups(List<TournamentMatch> sectionMatches) {
    final matchesByRound = groupBy(sectionMatches, (m) => m.roundNumber);
    final roundKeys = matchesByRound.keys.toList()..sort();
    final List<Widget> widgets = [];
    for (final round in roundKeys) {
      final roundMatches = matchesByRound[round]!;
      widgets.add(
        Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: ExpansionTile(
            key: PageStorageKey<String>(
              'round-$round-${sectionMatches.hashCode}',
            ),
            initiallyExpanded: true,
            title: Text(_roundHeaderLabel(round, roundMatches)),
            children: _buildMatchCards(roundMatches),
          ),
        ),
      );
    }
    return widgets;
  }

  List<Widget> _buildMatchCards(List<TournamentMatch> matches) {
    return matches
        .map(
          (m) => Card(
            color: m.id == widget.focusMatchId
                ? Theme.of(context).colorScheme.primaryContainer
                : null,
            child: ListTile(
              title: Text(_matchTitle(m)),
              subtitle: Text(_matchSubtitle(m)),
              trailing: m.participantAId != null && m.participantBId != null
                  ? IconButton(
                      icon: Icon(
                        m.status == MatchStatus.completed
                            ? Icons.edit
                            : Icons.check,
                      ),
                      onPressed: () => _enterResult(m),
                    )
                  : null,
            ),
          ),
        )
        .toList();
  }

  Future<void> _enterResult(TournamentMatch match) async {
    final tournament = _tournament!;
    final gamesToWin = tournament.bestOf.gamesToWin;
    int gamesA = match.gamesWonA;
    int gamesB = match.gamesWonB;
    bool isDraw = match.isDraw;

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(_matchTitle(match)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'BO${tournament.bestOf.games} ($gamesToWin manche(s) pour gagner)',
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Column(
                    children: [
                      Text(_playerLabel(match.participantAId)),
                      _ScoreStepper(
                        value: gamesA,
                        onChanged: (v) => setDialogState(() => gamesA = v),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      Text(_playerLabel(match.participantBId)),
                      _ScoreStepper(
                        value: gamesB,
                        onChanged: (v) => setDialogState(() => gamesB = v),
                      ),
                    ],
                  ),
                ],
              ),
              if (tournament.format == TournamentFormat.ligue ||
                  tournament.format == TournamentFormat.swiss)
                CheckboxListTile(
                  title: const Text('Match nul (temps écoulé)'),
                  value: isDraw,
                  onChanged: (v) => setDialogState(() => isDraw = v ?? false),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Valider'),
            ),
          ],
        ),
      ),
    );

    if (result == true && mounted) {
      await context.read<TournamentProvider>().reportResult(
        tournament: tournament,
        match: match,
        gamesA: gamesA,
        gamesB: gamesB,
        isDraw: isDraw,
      );
      await _load();
    }
  }

  Future<void> _changeStatus(String action) async {
    final provider = context.read<TournamentProvider>();
    final t = _tournament!;
    switch (action) {
      case 'pause':
        await provider.pauseTournament(t);
        break;
      case 'resume':
        await provider.resumeTournament(t);
        break;
      case 'close':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Clôturer le tournoi'),
            content: const Text(
              'Le tournoi restera consultable mais ne sera plus modifiable. Continuer ?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Annuler'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Clôturer'),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          await provider.closeTournament(t);
        }
        break;
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _tournament == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final t = _tournament!;

    return Scaffold(
      appBar: AppBar(
        title: Text(t.name),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Matchs'),
            Tab(text: 'Classement'),
            Tab(text: 'Participants'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _showTimer
                ? 'Masquer le chronomètre'
                : 'Afficher le chronomètre',
            icon: Icon(_showTimer ? Icons.timer_off : Icons.timer),
            onPressed: () => setState(() => _showTimer = !_showTimer),
          ),
          IconButton(
            tooltip: 'Récapitulatif',
            icon: const Icon(Icons.grid_view),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => TournamentRecapScreen(
                  tournament: t,
                  participants: _participants,
                  matches: _matches,
                  playersById: _playersById,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Points de vie',
            icon: const Icon(Icons.favorite),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => LifePointsScreen(gameId: widget.tournamentId),
              ),
            ),
          ),
          PopupMenuButton<String>(
            onSelected: _changeStatus,
            itemBuilder: (ctx) => [
              if (t.status == TournamentStatus.active)
                const PopupMenuItem(
                  value: 'pause',
                  child: Text('Mettre en pause'),
                ),
              if (t.status == TournamentStatus.paused)
                const PopupMenuItem(value: 'resume', child: Text('Reprendre')),
              if (t.status != TournamentStatus.closed)
                const PopupMenuItem(value: 'close', child: Text('Clôturer')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Visibility(
            visible: _showTimer,
            maintainState: true,
            child: TournamentTimerBar(tournamentId: widget.tournamentId),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                ListView(
                  padding: const EdgeInsets.all(8),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Wrap(
                        spacing: 8,
                        children: [
                          Chip(label: Text(t.format.label)),
                          Chip(label: Text(t.era.label)),
                          Chip(label: Text('BO${t.bestOf.games}')),
                          Chip(label: Text(t.status.label)),
                        ],
                      ),
                    ),
                    ..._buildMatchesContent(t),
                  ],
                ),
                Column(
                  children: [
                    if (t.format == TournamentFormat.swiss)
                      _buildSwissRoundSelector(t),
                    Expanded(child: _buildStandingsListView(t)),
                    if (t.format == TournamentFormat.swiss)
                      _buildTiebreakLegend(),
                  ],
                ),
                _buildParticipantsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Numéros de round suisse (bracketSlot=group) disponibles pour ce tournoi.
  List<int> _swissRoundNumbers() {
    final rounds =
        _matches
            .where((m) => m.bracketSlot == BracketSlot.group)
            .map((m) => m.roundNumber)
            .toSet()
            .toList()
          ..sort();
    return rounds;
  }

  /// Barre de sélection du round suisse à afficher dans l'onglet Classement.
  /// Permet de consulter le classement provisoire figé à n'importe quel round suisse,
  /// même une fois le tournoi passé en phase de Top.
  Widget _buildSwissRoundSelector(Tournament t) {
    final rounds = _swissRoundNumbers();
    if (rounds.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: DropdownButtonFormField<int?>(
        initialValue: _selectedSwissRoundView,
        decoration: const InputDecoration(
          labelText: 'Classement à afficher',
          border: OutlineInputBorder(),
        ),
        items: [
          DropdownMenuItem<int?>(
            value: null,
            child: Text(
              t.swissTopStarted
                  ? 'Classement du Top (actuel)'
                  : 'Classement actuel',
            ),
          ),
          for (final r in rounds)
            DropdownMenuItem<int?>(value: r, child: Text('Round suisse $r')),
        ],
        onChanged: (value) => setState(() => _selectedSwissRoundView = value),
      ),
    );
  }

  /// Classement à afficher compte tenu du round suisse sélectionné (le cas échéant).
  /// Si le round consulté est antérieur à l'abandon d'un joueur, celui-ci garde son
  /// classement réellement acquis à ce moment-là (fidélité historique) ; sinon (round
  /// courant, ou round postérieur à son abandon) il est repoussé en fin de classement.
  List<StandingEntry> get _standingsToDisplay {
    final t = _tournament;
    if (t != null &&
        t.format == TournamentFormat.swiss &&
        _selectedSwissRoundView != null) {
      final filtered = _matches
          .where(
            (m) =>
                m.bracketSlot == BracketSlot.group &&
                m.roundNumber <= _selectedSwissRoundView!,
          )
          .toList();
      final standings = SwissEngine.computeSwissRoundsStandings(
        _participants,
        filtered,
      );
      final Set<String> droppedByThisRound = {
        for (final p in _participants)
          if (p.dropped &&
              p.droppedAtRound != null &&
              p.droppedAtRound! <= _selectedSwissRoundView!)
            p.id,
      };
      if (droppedByThisRound.isEmpty) return standings;
      final active = standings
          .where((s) => !droppedByThisRound.contains(s.participantId))
          .toList();
      final dropped = standings
          .where((s) => droppedByThisRound.contains(s.participantId))
          .toList();
      final reordered = [...active, ...dropped];
      for (int i = 0; i < reordered.length; i++) {
        reordered[i].rank = i + 1;
        if (droppedByThisRound.contains(reordered[i].participantId)) {
          final existingNote = reordered[i].note;
          reordered[i].note = (existingNote == null || existingNote.isEmpty)
              ? 'Abandon'
              : '$existingNote • Abandon';
        }
      }
      return reordered;
    }
    return _standings;
  }

  Widget _buildStandingsListView(Tournament t) {
    if (t.format == TournamentFormat.worldCup) {
      return ListView(
        padding: const EdgeInsets.all(8),
        children: _buildWorldCupStandingsContent(t),
      );
    }
    final standings = _standingsToDisplay;
    final bool historicalSwissView =
        t.format == TournamentFormat.swiss && _selectedSwissRoundView != null;
    final Set<String> droppedIds = {
      for (final p in _participants)
        if (p.dropped) p.id,
    };
    return ListView.builder(
      itemCount: standings.length,
      itemBuilder: (context, index) {
        final s = standings[index];
        final isDropped = droppedIds.contains(s.participantId);
        final showSwissPoints =
            historicalSwissView ||
            (t.format == TournamentFormat.swiss && !t.swissTopStarted);
        final showSwissTiebreak =
            showSwissPoints && (s.note?.isNotEmpty ?? false);
        final isExpanded = _expandedStandingIds.contains(s.participantId);
        return ListTile(
          leading: CircleAvatar(child: Text('${s.rank}')),
          title: Row(
            children: [
              Flexible(child: Text(_playerLabel(s.participantId))),
              if (isDropped)
                const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: Chip(
                    label: Text('Abandon'),
                    visualDensity: VisualDensity.compact,
                    backgroundColor: Colors.redAccent,
                    labelStyle: TextStyle(color: Colors.white),
                  ),
                ),
            ],
          ),
          // Par défaut : seuls le nom et les points sont visibles. Un tap sur la ligne
          // dévoile le détail (victoires/nuls/défaites, manches, départage) ; un second
          // tap le remasque.
          subtitle: isExpanded
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${s.matchWins}V ${s.matchDraws}N ${s.matchLosses}D • Manches: ${s.gamesWon}-${s.gamesLost}',
                    ),
                    if (showSwissTiebreak)
                      Row(
                        children: [
                          const Text(
                            '• ',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Expanded(
                            child: Text(
                              s.note!,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                  ],
                )
              : null,
          trailing: showSwissPoints ? Text('${s.points} pts') : null,
          onTap: () {
            setState(() {
              if (isExpanded) {
                _expandedStandingIds.remove(s.participantId);
              } else {
                _expandedStandingIds.add(s.participantId);
              }
            });
          },
        );
      },
    );
  }

  /// Note explicative des sigles de départage utilisés en phase suisse, masquée par
  /// défaut et dépliée au tap (comme les lignes de classement).
  Widget _buildTiebreakLegend() {
    return Card(
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: InkWell(
        onTap: () => setState(() => _legendExpanded = !_legendExpanded),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.info_outline, size: 18),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Que signifient BH, EX, Diff, G ?',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  Icon(_legendExpanded ? Icons.expand_less : Icons.expand_more),
                ],
              ),
              if (_legendExpanded) ...[
                const SizedBox(height: 8),
                const Text(
                  'Ces critères départagent les joueurs à égalité de points, dans '
                  'l\'ordre : Points, puis :',
                ),
                const SizedBox(height: 4),
                const Text(
                  '• BH (Buchholz) : somme des points de tous les adversaires '
                  'rencontrés (plus il est élevé, plus le parcours a été difficile).',
                  style: TextStyle(fontSize: 12),
                ),
                const Text(
                  '• EX (Exemptions) : nombre de fois où le joueur a eu un bye '
                  '(moins de byes est un avantage au départage).',
                  style: TextStyle(fontSize: 12),
                ),
                const Text(
                  '• Diff : différence entre manches gagnées et perdues sur '
                  'tout le tournoi.',
                  style: TextStyle(fontSize: 12),
                ),
                const Text(
                  '• G : nombre total de manches gagnées.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildParticipantsTab() {
    final sortedParticipants = [..._participants]
      ..sort((a, b) => _playerLabel(a.id).compareTo(_playerLabel(b.id)));
    return ListView(
      padding: const EdgeInsets.all(8),
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Text(
            'Le deck choisi ici est rétroactif sur tout le tournoi.',
            style: TextStyle(fontStyle: FontStyle.italic),
          ),
        ),
        ...sortedParticipants.map((participant) {
          final player = _playersById[participant.playerId];
          final decks = player?.decks ?? const <Deck>[];
          final currentDeckId = decks.any((d) => d.id == participant.deckId)
              ? participant.deckId
              : null;
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          player?.pseudo ?? '???',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      if (participant.dropped)
                        const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: Chip(
                            label: Text('Abandon'),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      if (!participant.dropped)
                        IconButton(
                          tooltip: 'Déclarer un abandon (drop)',
                          icon: const Icon(Icons.person_off_outlined),
                          onPressed: () => _dropParticipant(participant),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String?>(
                    initialValue: currentDeckId,
                    decoration: const InputDecoration(
                      labelText: 'Deck du tournoi',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Deck non renseigné'),
                      ),
                      ...decks.map(
                        (d) => DropdownMenuItem<String?>(
                          value: d.id,
                          child: Text(d.name),
                        ),
                      ),
                    ],
                    onChanged: (v) => _setParticipantDeck(participant, v),
                  ),
                  const SizedBox(height: 6),
                  Text(_deckLabel(participant)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      IconButton(
                        tooltip: 'Créer un deck',
                        icon: const Icon(Icons.add_box_outlined),
                        onPressed: () => _createDeckForParticipant(participant),
                      ),
                      IconButton(
                        tooltip: 'Modifier le deck sélectionné',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: participant.deckId == null
                            ? null
                            : () => _editDeckForParticipant(participant),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  /// Déclare l'abandon (drop) d'un participant après confirmation explicite de
  /// l'utilisateur. Aucune réintégration possible ensuite : l'action est définitive.
  Future<void> _dropParticipant(Participant participant) async {
    final player = _playersById[participant.playerId];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Déclarer un abandon'),
        content: Text(
          '${player?.pseudo ?? "Ce joueur"} sera classé dernier et ne sera plus '
          'jamais re-pairé dans les prochains rounds. Tous ses matchs restants '
          'seront perdus par forfait. Cette action est définitive.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('OK, il abandonne'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await context.read<TournamentProvider>().dropParticipant(
      tournament: _tournament!,
      participant: participant,
    );
    await _load();
  }

  /// Contenu de l'onglet Matchs. Pour le format Bracket (double élimination), le main
  /// bracket et le looser bracket sont affichés dans deux sections vraiment indépendantes
  /// (numérotation de round propre à chacune, indicateur "Round x/y") : le looser bracket
  /// est affiché avant le main bracket, et n'apparaît pas tant qu'il est vide. Pour les
  /// autres formats, un rendu générique groupé par round est utilisé.
  List<Widget> _buildMatchesContent(Tournament t) {
    if (t.format == TournamentFormat.bracket) {
      final looserMatches = _matches
          .where((m) => m.bracketSlot == BracketSlot.looserBracket)
          .toList();
      final mainMatches = _matches
          .where((m) => m.bracketSlot != BracketSlot.looserBracket)
          .toList();

      return [
        if (looserMatches.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Text(
              'Looser Bracket (${_roundProgressLabel(looserMatches)})',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          ..._buildRoundGroups(looserMatches),
          const Divider(height: 24),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Text(
            'Main Bracket (${_roundProgressLabel(mainMatches)})',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        ..._buildRoundGroups(mainMatches),
      ];
    }

    if (t.format == TournamentFormat.worldCup) {
      final groupMatches = _matches
          .where((m) => m.bracketSlot == BracketSlot.group)
          .toList();
      final finalMatches = _matches
          .where((m) => m.bracketSlot != BracketSlot.group)
          .toList();
      final byRound = groupBy(groupMatches, (m) => m.roundNumber);
      final roundKeys = byRound.keys.toList()..sort();
      final groupNumbers =
          _participants
              .map((p) => p.groupNumber)
              .whereType<int>()
              .toSet()
              .toList()
            ..sort();
      final List<Widget> content = [];
      for (final r in roundKeys) {
        final roundContent = <Widget>[];
        for (final g in groupNumbers) {
          final groupRoundMatches =
              byRound[r]!.where((m) => m.groupNumber == g).toList()
                ..sort((a, b) => a.position.compareTo(b.position));
          if (groupRoundMatches.isEmpty) continue;
          roundContent.add(
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              child: Text(
                'Poule ${String.fromCharCode(64 + g)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          );
          roundContent.addAll(_buildMatchCards(groupRoundMatches));
        }
        content.add(
          Card(
            margin: const EdgeInsets.symmetric(vertical: 4),
            child: ExpansionTile(
              key: PageStorageKey<String>('world-cup-round-$r'),
              initiallyExpanded: true,
              title: Text('Round $r'),
              children: roundContent,
            ),
          ),
        );
      }
      if (finalMatches.isNotEmpty) {
        content.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Text(
              'Phase finale',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
        );
        content.addAll(_buildRoundGroups(finalMatches));
      }
      return content;
    }

    return _buildRoundGroups(_matches);
  }

  List<Widget> _buildWorldCupStandingsContent(Tournament t) {
    final groupMatches = _matches
        .where((m) => m.bracketSlot == BracketSlot.group)
        .toList();
    final groupNumbers =
        _participants
            .map((p) => p.groupNumber)
            .whereType<int>()
            .toSet()
            .toList()
          ..sort();
    final List<Widget> widgets = [];
    for (final g in groupNumbers) {
      final groupParticipants = _participants
          .where((p) => p.groupNumber == g)
          .toList();
      final standings = EngineCommon.roundRobinStandings(
        groupParticipants,
        groupMatches.where((m) => m.groupNumber == g).toList(),
      );
      widgets.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Text(
            'Classement Poule ${String.fromCharCode(64 + g)}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      );
      widgets.addAll(
        standings.map(
          (s) => ListTile(
            leading: CircleAvatar(child: Text('${s.rank}')),
            title: Text(_playerLabel(s.participantId)),
            subtitle: Text(
              '${s.matchWins}V ${s.matchDraws}N ${s.matchLosses}D • Manches: ${s.gamesWon}-${s.gamesLost}',
            ),
            trailing: Text('${s.points} pts'),
          ),
        ),
      );
      widgets.add(const Divider(height: 14));
    }

    final finalMatches = _matches
        .where((m) => m.bracketSlot != BracketSlot.group)
        .toList();
    if (finalMatches.isNotEmpty) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Text(
            'Classement phase finale',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      );
      widgets.addAll(
        _standings.map(
          (s) => ListTile(
            leading: CircleAvatar(child: Text('${s.rank}')),
            title: Text(_playerLabel(s.participantId)),
            subtitle: Text(
              '${s.matchWins}V ${s.matchDraws}N ${s.matchLosses}D',
            ),
          ),
        ),
      );
    }
    return widgets;
  }
}

class _ScoreStepper extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const _ScoreStepper({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: value > 0 ? () => onChanged(value - 1) : null,
        ),
        Text('$value', style: const TextStyle(fontSize: 18)),
        IconButton(
          icon: const Icon(Icons.add_circle_outline),
          onPressed: () => onChanged(value + 1),
        ),
      ],
    );
  }
}
