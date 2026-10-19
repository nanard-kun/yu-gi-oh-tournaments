import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/deck.dart';
import '../../models/enums.dart';
import '../../models/friendly.dart';
import '../../models/friendly_match.dart';
import '../../models/friendly_participant.dart';
import '../../models/player.dart';
import '../../providers/friendly_provider.dart';
import '../../providers/player_provider.dart';
import '../../services/friendly_service.dart';
import '../life_points_screen.dart';
import '../players/deck_form_screen.dart';

class FriendlyDetailScreen extends StatefulWidget {
  final String friendlyId;

  const FriendlyDetailScreen({super.key, required this.friendlyId});

  @override
  State<FriendlyDetailScreen> createState() => _FriendlyDetailScreenState();
}

class _FriendlyDetailScreenState extends State<FriendlyDetailScreen> {
  Friendly? _friendly;
  List<FriendlyParticipant> _participants = [];
  List<FriendlyMatch> _matches = [];
  Map<String, Player> _playersById = {};
  Map<String, FriendlyStandingEntry> _standingsByParticipant = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final friendlyProvider = context.read<FriendlyProvider>();
    final playerProvider = context.read<PlayerProvider>();
    if (playerProvider.players.isEmpty) {
      await playerProvider.loadPlayers();
    }

    final friendly = await friendlyProvider.service.getFriendlyById(
      widget.friendlyId,
    );
    if (friendly == null) {
      setState(() => _loading = false);
      return;
    }

    final participants = await friendlyProvider.getParticipants(friendly.id);
    final matches = await friendlyProvider.getMatches(friendly.id);
    final standings = await friendlyProvider.getStandings(friendly.id);

    setState(() {
      _friendly = friendly;
      _participants = participants;
      _matches = matches;
      _playersById = {for (final p in playerProvider.players) p.id: p};
      _standingsByParticipant = {for (final s in standings) s.participantId: s};
      _loading = false;
    });
  }

  String _playerLabel(String participantId) {
    final participant = _participants.firstWhereOrNull(
      (p) => p.id == participantId,
    );
    if (participant == null) return '???';
    return _playersById[participant.playerId]?.pseudo ?? '???';
  }

  String _deckLabel(FriendlyParticipant participant) {
    if (participant.deckId != null) {
      final player = _playersById[participant.playerId];
      final deck = player?.decks.firstWhereOrNull(
        (d) => d.id == participant.deckId,
      );
      if (deck != null)
        return '${deck.name} • ${deck.archetype.isEmpty ? 'Sans archétype' : deck.archetype}';
    }
    if ((participant.adHocDeckName ?? '').trim().isNotEmpty) {
      return participant.adHocDeckName!.trim();
    }
    return 'Deck non renseigné';
  }

  Deck? _deckForPlayerById(String playerId, String? deckId) {
    if (deckId == null) return null;
    final player = _playersById[playerId];
    return player?.decks.firstWhereOrNull((d) => d.id == deckId);
  }

  String _deckNameForMatch(FriendlyParticipant participant, String? deckId) {
    final deck = _deckForPlayerById(participant.playerId, deckId);
    if (deck != null) return deck.name;
    return _deckLabel(participant);
  }

  Future<void> _setParticipantDeck(
    FriendlyParticipant participant,
    String? deckId,
  ) async {
    await context.read<FriendlyProvider>().service.setParticipantDeck(
      participant: participant,
      deckId: deckId,
    );
    await _load();
  }

  Future<void> _createDeckForParticipant(
    FriendlyParticipant participant,
  ) async {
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

  Future<void> _editDeckForParticipant(FriendlyParticipant participant) async {
    if (participant.deckId == null) return;
    final player = _playersById[participant.playerId];
    final deck = _deckForPlayerById(participant.playerId, participant.deckId);
    if (player == null || deck == null) return;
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

  Future<(String?, String?)?> _pickDecksForMatch(
    FriendlyParticipant participantA,
    FriendlyParticipant participantB,
  ) async {
    final playerA = _playersById[participantA.playerId];
    final playerB = _playersById[participantB.playerId];
    if (playerA == null || playerB == null) return null;

    String? selectedDeckA = participantA.deckId;
    String? selectedDeckB = participantB.deckId;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Decks de la partie'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String?>(
                initialValue: selectedDeckA,
                decoration: InputDecoration(
                  labelText: 'Deck de ${playerA.pseudo}',
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Deck non renseigné'),
                  ),
                  ...playerA.decks.map(
                    (d) => DropdownMenuItem<String?>(
                      value: d.id,
                      child: Text(d.name),
                    ),
                  ),
                ],
                onChanged: (v) => setDialogState(() => selectedDeckA = v),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String?>(
                initialValue: selectedDeckB,
                decoration: InputDecoration(
                  labelText: 'Deck de ${playerB.pseudo}',
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Deck non renseigné'),
                  ),
                  ...playerB.decks.map(
                    (d) => DropdownMenuItem<String?>(
                      value: d.id,
                      child: Text(d.name),
                    ),
                  ),
                ],
                onChanged: (v) => setDialogState(() => selectedDeckB = v),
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

    if (confirmed != true) return null;
    return (selectedDeckA, selectedDeckB);
  }

  Future<void> _addPlayer() async {
    final friendly = _friendly!;
    final allPlayers = context.read<PlayerProvider>().players;
    final currentIds = _participants.map((p) => p.playerId).toSet();
    final availablePlayers = allPlayers
        .where((p) => !currentIds.contains(p.id))
        .toList();
    if (availablePlayers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tous les joueurs sont déjà ajoutés.')),
      );
      return;
    }

    final selectedPlayer = await showDialog<Player>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Ajouter un joueur'),
        children: availablePlayers
            .map(
              (p) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, p),
                child: Text('${p.pseudo} (${p.prenom} ${p.nom})'),
              ),
            )
            .toList(),
      ),
    );
    if (selectedPlayer == null || !mounted) return;

    final selectedDeckId = await _pickDeckIdForPlayer(selectedPlayer);
    if (!mounted) return;
    try {
      await context.read<FriendlyProvider>().service.addParticipant(
        friendly: friendly,
        playerId: selectedPlayer.id,
        deckId: selectedDeckId,
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Erreur: $e')));
    }
  }

  Future<String?> _pickDeckIdForPlayer(Player player) async {
    final decks = player.decks;
    if (decks.isEmpty) return null;
    final selected = await showDialog<Deck?>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Choisir un deck (optionnel)'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('Aucun deck'),
          ),
          ...decks.map(
            (d) => SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, d),
              child: Text(d.name),
            ),
          ),
        ],
      ),
    );
    return selected?.id;
  }

  Future<void> _createSingleMatch() async {
    final pair = await _pickParticipantsPair();
    if (pair == null || !mounted) return;
    final decks = await _pickDecksForMatch(pair.$1, pair.$2);
    if (decks == null || !mounted) return;

    int outcome = 1;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Créer une manche'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_playerLabel(pair.$1.id)} vs ${_playerLabel(pair.$2.id)}',
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: outcome,
                decoration: const InputDecoration(labelText: 'Résultat'),
                items: [
                  DropdownMenuItem(
                    value: 1,
                    child: Text('Victoire de ${_playerLabel(pair.$1.id)}'),
                  ),
                  const DropdownMenuItem(value: 0, child: Text('Match nul')),
                  DropdownMenuItem(
                    value: -1,
                    child: Text('Victoire de ${_playerLabel(pair.$2.id)}'),
                  ),
                ],
                onChanged: (v) => setDialogState(() => outcome = v ?? 1),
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
    if (confirmed != true || !mounted) return;

    await context.read<FriendlyProvider>().service.recordSingleMatch(
      friendly: _friendly!,
      participantA: pair.$1,
      participantB: pair.$2,
      outcome: outcome,
      deckAId: decks.$1,
      deckBId: decks.$2,
    );
    await _load();
  }

  Future<void> _createBo3Match() async {
    final pair = await _pickParticipantsPair();
    if (pair == null || !mounted) return;
    final decks = await _pickDecksForMatch(pair.$1, pair.$2);
    if (decks == null || !mounted) return;

    int gamesA = 2;
    int gamesB = 0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Créer un match BO3'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${_playerLabel(pair.$1.id)} vs ${_playerLabel(pair.$2.id)}',
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Column(
                    children: [
                      Text(_playerLabel(pair.$1.id)),
                      _ScoreStepper(
                        value: gamesA,
                        max: 2,
                        onChanged: (v) => setDialogState(() => gamesA = v),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      Text(_playerLabel(pair.$2.id)),
                      _ScoreStepper(
                        value: gamesB,
                        max: 2,
                        onChanged: (v) => setDialogState(() => gamesB = v),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text('Le score ne peut pas être à égalité.'),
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
    if (confirmed != true || !mounted) return;

    try {
      await context.read<FriendlyProvider>().service.recordBo3Match(
        friendly: _friendly!,
        participantA: pair.$1,
        participantB: pair.$2,
        gamesA: gamesA,
        gamesB: gamesB,
        deckAId: decks.$1,
        deckBId: decks.$2,
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Erreur: $e')));
    }
  }

  Future<(FriendlyParticipant, FriendlyParticipant)?>
  _pickParticipantsPair() async {
    if (_participants.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Il faut au moins 2 joueurs dans l\'amical.'),
        ),
      );
      return null;
    }

    FriendlyParticipant? participantA = _participants.first;
    FriendlyParticipant? participantB = _participants.length > 1
        ? _participants[1]
        : null;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Choisir les joueurs'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<FriendlyParticipant>(
                initialValue: participantA,
                decoration: const InputDecoration(labelText: 'Joueur 1'),
                items: _participants
                    .map(
                      (p) => DropdownMenuItem(
                        value: p,
                        child: Text(_playerLabel(p.id)),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setDialogState(() => participantA = v),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<FriendlyParticipant>(
                initialValue: participantB,
                decoration: const InputDecoration(labelText: 'Joueur 2'),
                items: _participants
                    .where((p) => p.id != participantA?.id)
                    .map(
                      (p) => DropdownMenuItem(
                        value: p,
                        child: Text(_playerLabel(p.id)),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setDialogState(() => participantB = v),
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

    if (confirmed != true || participantA == null || participantB == null)
      return null;
    if (participantA!.id == participantB!.id) return null;
    return (participantA!, participantB!);
  }

  Future<void> _showHistory() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (ctx, scrollController) => ListView.builder(
          controller: scrollController,
          itemCount: _matches.length,
          itemBuilder: (ctx, index) {
            final m = _matches[_matches.length - 1 - index];
            final leftParticipant = _participants.firstWhereOrNull(
              (p) => p.id == m.participantAId,
            );
            final rightParticipant = _participants.firstWhereOrNull(
              (p) => p.id == m.participantBId,
            );
            final left = _playerLabel(m.participantAId);
            final right = _playerLabel(m.participantBId);
            final leftDeck = leftParticipant == null
                ? '-'
                : _deckNameForMatch(
                    leftParticipant,
                    m.deckAId ?? leftParticipant.deckId,
                  );
            final rightDeck = rightParticipant == null
                ? '-'
                : _deckNameForMatch(
                    rightParticipant,
                    m.deckBId ?? rightParticipant.deckId,
                  );
            final result = m.isDraw
                ? 'Nul ${m.gamesWonA}-${m.gamesWonB}'
                : '${m.gamesWonA}-${m.gamesWonB} • Vainqueur: ${_playerLabel(m.winnerParticipantId!)}';
            return ListTile(
              leading: const Icon(Icons.history),
              title: Text('$left ($leftDeck) vs $right ($rightDeck)'),
              subtitle: Text('${m.encounterType} • $result'),
              trailing: Text(
                '${m.createdAt.day.toString().padLeft(2, '0')}/${m.createdAt.month.toString().padLeft(2, '0')}',
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _closeFriendly() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clôturer l\'amical'),
        content: const Text(
          'L\'amical restera consultable mais ne sera plus modifiable. Continuer ?',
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
      if (!mounted) return;
      await context.read<FriendlyProvider>().closeFriendly(_friendly!);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _friendly == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final friendly = _friendly!;
    final standingsRows = _participants
      ..sort((a, b) {
        final sa = _standingsByParticipant[a.id];
        final sb = _standingsByParticipant[b.id];
        final delta = (sb?.wins ?? 0) - (sa?.wins ?? 0);
        if (delta != 0) return delta;
        return _playerLabel(a.id).compareTo(_playerLabel(b.id));
      });

    return Scaffold(
      appBar: AppBar(
        title: Text(friendly.name),
        actions: [
          IconButton(
            tooltip: 'Points de vie',
            icon: const Icon(Icons.favorite),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => LifePointsScreen(gameId: widget.friendlyId),
              ),
            ),
          ),
          if (friendly.status == FriendlyStatus.active)
            IconButton(
              tooltip: 'Clôturer',
              icon: const Icon(Icons.lock_outline),
              onPressed: _closeFriendly,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Wrap(
            spacing: 8,
            children: [
              Chip(label: Text('Amical')),
              Chip(label: Text(friendly.era.label)),
              Chip(label: Text(friendly.status.label)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              FilledButton.icon(
                onPressed: friendly.status == FriendlyStatus.active
                    ? _addPlayer
                    : null,
                icon: const Icon(Icons.person_add),
                label: const Text('Ajouter un joueur'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _showHistory,
                icon: const Icon(Icons.history),
                label: const Text('Historique'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: friendly.status == FriendlyStatus.active
                      ? _createSingleMatch
                      : null,
                  icon: const Icon(Icons.sports_score),
                  label: const Text('Créer une manche'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: friendly.status == FriendlyStatus.active
                      ? _createBo3Match
                      : null,
                  icon: const Icon(Icons.scoreboard),
                  label: const Text('Créer un match BO3'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Joueurs', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ...standingsRows.map((p) {
            final player = _playersById[p.playerId];
            final standing = _standingsByParticipant[p.id];
            final decks = player?.decks ?? const <Deck>[];
            final currentDeckId = decks.any((d) => d.id == p.deckId)
                ? p.deckId
                : null;
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      player?.pseudo ?? '???',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String?>(
                      initialValue: currentDeckId,
                      decoration: const InputDecoration(
                        labelText: 'Deck par défaut',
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
                      onChanged: (v) => _setParticipantDeck(p, v),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_deckLabel(p)} • ${standing?.wins ?? 0}V ${standing?.draws ?? 0}N ${standing?.losses ?? 0}D',
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        IconButton(
                          tooltip: 'Créer un deck',
                          icon: const Icon(Icons.add_box_outlined),
                          onPressed: () => _createDeckForParticipant(p),
                        ),
                        IconButton(
                          tooltip: 'Modifier le deck sélectionné',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: p.deckId == null
                              ? null
                              : () => _editDeckForParticipant(p),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _ScoreStepper extends StatelessWidget {
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  const _ScoreStepper({
    required this.value,
    required this.max,
    required this.onChanged,
  });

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
          onPressed: value < max ? () => onChanged(value + 1) : null,
        ),
      ],
    );
  }
}
