import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/deck.dart';
import '../../models/enums.dart';
import '../../models/player.dart';
import '../../providers/friendly_provider.dart';
import '../../providers/player_provider.dart';
import '../../services/friendly_service.dart';
import 'friendly_detail_screen.dart';

class _ParticipantDraft {
  final Player player;
  Deck? deck;
  String adHocDeckName = '';

  _ParticipantDraft(this.player);
}

class FriendlyCreationScreen extends StatefulWidget {
  const FriendlyCreationScreen({super.key});

  @override
  State<FriendlyCreationScreen> createState() => _FriendlyCreationScreenState();
}

class _FriendlyCreationScreenState extends State<FriendlyCreationScreen> {
  final TextEditingController _nameController = TextEditingController();
  Era _era = Era.moderne;
  bool _saving = false;
  final List<_ParticipantDraft> _participants = [];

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
    super.dispose();
  }

  Future<void> _addExistingPlayer() async {
    final players = context.read<PlayerProvider>().players;
    final available = players
        .where((p) => !_participants.any((d) => d.player.id == p.id))
        .toList();
    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tous les joueurs sont déjà ajoutés.')),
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

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Le nom est requis.')));
      return;
    }
    if (_participants.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Il faut au minimum 2 joueurs.')),
      );
      return;
    }
    setState(() => _saving = true);
    final selections = _participants
        .map(
          (d) => FriendlyParticipantSelection(
            playerId: d.player.id,
            deckId: d.deck?.id,
            adHocDeckName: d.deck == null && d.adHocDeckName.trim().isNotEmpty
                ? d.adHocDeckName.trim()
                : null,
          ),
        )
        .toList();
    try {
      final friendly = await context.read<FriendlyProvider>().createFriendly(
        name: name,
        era: _era,
        selections: selections,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => FriendlyDetailScreen(friendlyId: friendly.id),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Erreur: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nouvel amical')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Nom de l\'amical'),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<Era>(
              initialValue: _era,
              decoration: const InputDecoration(labelText: 'Époque'),
              items: Era.values
                  .map((e) => DropdownMenuItem(value: e, child: Text(e.label)))
                  .toList(),
              onChanged: (v) => setState(() => _era = v ?? _era),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Joueurs (${_participants.length})',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.person_add),
                  tooltip: 'Ajouter un joueur',
                  onPressed: _addExistingPlayer,
                ),
              ],
            ),
            ..._participants.map(
              (draft) => Card(
                child: ListTile(
                  title: Text(draft.player.pseudo),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (draft.player.decks.isNotEmpty)
                        DropdownButton<Deck?>(
                          hint: const Text('Deck non renseigné'),
                          value: draft.deck,
                          items: [
                            const DropdownMenuItem<Deck?>(
                              value: null,
                              child: Text('Deck non renseigné'),
                            ),
                            ...draft.player.decks.map(
                              (d) => DropdownMenuItem<Deck?>(
                                value: d,
                                child: Text(d.name),
                              ),
                            ),
                          ],
                          onChanged: (d) => setState(() => draft.deck = d),
                        )
                      else
                        const Text('Aucun deck sauvegardé'),
                      if (draft.deck == null)
                        TextField(
                          decoration: const InputDecoration(
                            labelText: 'Nom de deck libre (optionnel)',
                          ),
                          onChanged: (v) => draft.adHocDeckName = v,
                        ),
                    ],
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () =>
                        setState(() => _participants.remove(draft)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Créer l\'amical'),
            ),
          ],
        ),
      ),
    );
  }
}
