import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/deck.dart';
import '../../models/enums.dart';
import '../../models/player.dart';
import '../../providers/player_provider.dart';
import '../../providers/tournament_provider.dart';
import '../../services/tournament_service.dart';
import '../../services/tournament_engine/worldcup_engine.dart';
import '../players/player_form_screen.dart';
import 'tournament_detail_screen.dart';

const String _randomFormatSentinel = '__random__';
const String _randomEraSentinel = '__random__';

/// Une ligne de participant en cours de configuration pour le nouveau tournoi.
class _ParticipantDraft {
  final Player player;
  Deck? deck;
  String adHocDeckName = '';
  _ParticipantDraft(this.player);
}

/// Écran de création d'un tournoi : format, époque, options spécifiques, participants + decks.
class TournamentCreationScreen extends StatefulWidget {
  const TournamentCreationScreen({super.key});

  @override
  State<TournamentCreationScreen> createState() =>
      _TournamentCreationScreenState();
}

class _TournamentCreationScreenState extends State<TournamentCreationScreen> {
  final _nameController = TextEditingController();
  final _ladderRoundsController = TextEditingController(text: '5');

  String _formatChoice = _randomFormatSentinel;
  String _eraChoice = _randomEraSentinel;
  BestOf _bestOf = BestOf.bo3;
  bool _doubleRoundRobin = false;
  bool _randomizeSeeding = true;
  int? _worldCupTopSize;

  final List<_ParticipantDraft> _participants = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PlayerProvider>().loadPlayers();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ladderRoundsController.dispose();
    super.dispose();
  }

  Future<void> _addExistingPlayer() async {
    final players = context.read<PlayerProvider>().players;
    final available = players
        .where((p) => !_participants.any((d) => d.player.id == p.id))
        .toList();
    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tous les joueurs sont déjà inscrits.')),
      );
      return;
    }
    final selected = await showDialog<Player>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Choisir un joueur'),
        children: available
            .map(
              (p) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, p),
                child: Text('${p.pseudo} (${p.prenom} ${p.nom})'),
              ),
            )
            .toList(),
      ),
    );
    if (selected != null) {
      setState(() => _participants.add(_ParticipantDraft(selected)));
    }
  }

  Future<void> _createNewPlayerAndAdd() async {
    final result = await Navigator.of(context).push<PlayerFormResult>(
      MaterialPageRoute(builder: (_) => const PlayerFormScreen()),
    );
    if (result == null || !mounted) return;
    final player = await context.read<PlayerProvider>().createPlayer(
      pseudo: result.pseudo,
      nom: result.nom,
      prenom: result.prenom,
    );
    setState(() => _participants.add(_ParticipantDraft(player)));
  }

  Future<void> _createDeckForParticipant(_ParticipantDraft draft) async {
    // Réutilise un dialogue simple pour créer un deck rapide (nom, époque, archétype).
    final nameController = TextEditingController();
    final archetypeController = TextEditingController();
    Era era = Era.moderne;
    final result = await showDialog<Deck>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Nouveau deck'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Nom du deck'),
              ),
              DropdownButtonFormField<Era>(
                initialValue: era,
                decoration: const InputDecoration(labelText: 'Époque'),
                items: Era.values
                    .map(
                      (e) => DropdownMenuItem(value: e, child: Text(e.label)),
                    )
                    .toList(),
                onChanged: (v) => setDialogState(() => era = v ?? era),
              ),
              TextField(
                controller: archetypeController,
                decoration: const InputDecoration(labelText: 'Archétype'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () async {
                if (nameController.text.trim().isEmpty) return;
                final deck = await context.read<PlayerProvider>().createDeck(
                  playerId: draft.player.id,
                  name: nameController.text.trim(),
                  era: era,
                  archetype: archetypeController.text.trim(),
                );
                if (ctx.mounted) Navigator.pop(ctx, deck);
              },
              child: const Text('Créer'),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      setState(() => draft.deck = result);
    }
  }

  bool get _formatSupportsDoubleRoundRobin =>
      _formatChoice == TournamentFormat.ligue.name;
  bool get _formatIsLadder => _formatChoice == TournamentFormat.ladder.name;
  bool get _formatIsWorldCup => _formatChoice == TournamentFormat.worldCup.name;
  List<int> get _worldCupTopOptions {
    if (_participants.length == 8) return [4, 8];
    if (_participants.length == 16) return [4, 8, 16];
    return [];
  }

  Future<void> _submit() async {
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Le nom du tournoi est requis.')),
      );
      return;
    }
    if (_participants.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Il faut au moins 2 participants.')),
      );
      return;
    }
    if (_formatIsWorldCup &&
        _participants.length != 8 &&
        _participants.length != 16) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Le format Poule nécessite exactement 8 ou 16 participants.',
          ),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    final provider = context.read<TournamentProvider>();

    TournamentFormat format = _formatChoice == _randomFormatSentinel
        ? provider.pickRandomFormat()
        : TournamentFormat.fromName(_formatChoice);
    Era era = _eraChoice == _randomEraSentinel
        ? provider.pickRandomEra()
        : Era.fromName(_eraChoice);

    final selections = _participants
        .map(
          (d) => ParticipantSelection(
            playerId: d.player.id,
            deckId: d.deck?.id,
            adHocDeckName: d.deck == null && d.adHocDeckName.trim().isNotEmpty
                ? d.adHocDeckName.trim()
                : null,
          ),
        )
        .toList();

    try {
      final int? worldCupGroupCount = _formatIsWorldCup
          ? _participants.length ~/ 4
          : null;
      final int? worldCupTopSize = _formatIsWorldCup
          ? (_worldCupTopSize ?? (_participants.length == 8 ? 4 : 8))
          : null;
      final int? worldCupQualifiersPerGroup = _formatIsWorldCup
          ? WorldCupEngine.qualifiersPerGroupForTopSize(
              participantCount: _participants.length,
              topSize: worldCupTopSize!,
            )
          : null;

      final tournament = await provider.createTournament(
        name: _nameController.text.trim(),
        format: format,
        era: era,
        bestOf: _bestOf,
        selections: selections,
        doubleRoundRobin: _formatSupportsDoubleRoundRobin && _doubleRoundRobin,
        ladderTotalRounds: _formatIsLadder
            ? int.tryParse(_ladderRoundsController.text) ?? 5
            : null,
        worldCupGroupCount: worldCupGroupCount,
        worldCupQualifiersPerGroup: worldCupQualifiersPerGroup,
        randomizeSeeding: _randomizeSeeding,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => TournamentDetailScreen(tournamentId: tournament.id),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Erreur: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nouveau tournoi')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Nom du tournoi'),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _formatChoice,
              decoration: const InputDecoration(labelText: 'Format'),
              items: [
                const DropdownMenuItem(
                  value: _randomFormatSentinel,
                  child: Text('🎲 Choix aléatoire'),
                ),
                ...TournamentFormat.values.map(
                  (f) => DropdownMenuItem(value: f.name, child: Text(f.label)),
                ),
              ],
              onChanged: (v) =>
                  setState(() => _formatChoice = v ?? _formatChoice),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _eraChoice,
              decoration: const InputDecoration(labelText: 'Époque'),
              items: [
                const DropdownMenuItem(
                  value: _randomEraSentinel,
                  child: Text('🎲 Choix aléatoire'),
                ),
                ...Era.values.map(
                  (e) => DropdownMenuItem(value: e.name, child: Text(e.label)),
                ),
              ],
              onChanged: (v) => setState(() => _eraChoice = v ?? _eraChoice),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<BestOf>(
              initialValue: _bestOf,
              decoration: const InputDecoration(
                labelText: 'Format des matchs (Best Of)',
              ),
              items: BestOf.values
                  .map(
                    (b) =>
                        DropdownMenuItem(value: b, child: Text('BO${b.games}')),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _bestOf = v ?? _bestOf),
            ),
            if (_formatSupportsDoubleRoundRobin)
              CheckboxListTile(
                title: const Text(
                  'Aller / retour (chaque paire se rencontre 2 fois)',
                ),
                value: _doubleRoundRobin,
                onChanged: (v) =>
                    setState(() => _doubleRoundRobin = v ?? false),
              ),
            if (_formatIsLadder)
              TextField(
                controller: _ladderRoundsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Nombre de parties (rounds)',
                ),
              ),
            if (_formatIsWorldCup)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Format Poule : réservé à 8 ou 16 joueurs exactement.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    if (_worldCupTopOptions.isNotEmpty)
                      Builder(
                        builder: (context) {
                          final fallback = _participants.length == 8 ? 4 : 8;
                          final selected =
                              _worldCupTopOptions.contains(_worldCupTopSize)
                              ? _worldCupTopSize
                              : fallback;
                          return DropdownButtonFormField<int>(
                            initialValue: selected,
                            decoration: const InputDecoration(
                              labelText: 'Phase finale souhaitée',
                            ),
                            items: _worldCupTopOptions
                                .map(
                                  (top) => DropdownMenuItem(
                                    value: top,
                                    child: Text('Top $top'),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) =>
                                setState(() => _worldCupTopSize = v),
                          );
                        },
                      )
                    else
                      Text(
                        'Ajoute exactement 8 ou 16 joueurs pour choisir le Top final.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            CheckboxListTile(
              title: const Text(
                'Tirage au sort aléatoire des places/pairings de départ',
              ),
              value: _randomizeSeeding,
              onChanged: (v) => setState(() => _randomizeSeeding = v ?? true),
            ),
            const Divider(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Participants (${_participants.length})',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.person_add),
                      tooltip: 'Ajouter un joueur existant',
                      onPressed: _addExistingPlayer,
                    ),
                    IconButton(
                      icon: const Icon(Icons.person_add_alt_1),
                      tooltip: 'Créer un nouveau joueur',
                      onPressed: _createNewPlayerAndAdd,
                    ),
                  ],
                ),
              ],
            ),
            ..._participants.map(
              (draft) => Card(
                child: ListTile(
                  title: Text(draft.player.pseudo),
                  subtitle: draft.deck != null
                      ? Text(
                          'Deck: ${draft.deck!.name} (${draft.deck!.era.label})',
                        )
                      : (draft.player.decks.isNotEmpty
                            ? Wrap(
                                spacing: 8,
                                children: [
                                  const Text('Choisir un deck:'),
                                  DropdownButton<Deck>(
                                    hint: const Text('Aucun'),
                                    items: draft.player.decks
                                        .map(
                                          (d) => DropdownMenuItem(
                                            value: d,
                                            child: Text(d.name),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (d) =>
                                        setState(() => draft.deck = d),
                                  ),
                                ],
                              )
                            : const Text('Aucun deck existant')),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.add_box_outlined),
                        tooltip: 'Créer un deck',
                        onPressed: () => _createDeckForParticipant(draft),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () =>
                            setState(() => _participants.remove(draft)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Créer le tournoi'),
            ),
          ],
        ),
      ),
    );
  }
}
