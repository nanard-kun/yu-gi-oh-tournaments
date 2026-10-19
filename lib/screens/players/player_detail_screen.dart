import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/deck.dart';
import '../../models/player.dart';
import '../../providers/player_provider.dart';
import 'deck_form_screen.dart';

/// Détail d'un joueur : infos + liste de ses decks (CRUD).
class PlayerDetailScreen extends StatelessWidget {
  final Player player;
  const PlayerDetailScreen({super.key, required this.player});

  Future<void> _addDeck(BuildContext context) async {
    final result = await Navigator.of(context).push<DeckFormResult>(
      MaterialPageRoute(builder: (_) => DeckFormScreen(playerId: player.id)),
    );
    if (result == null || !context.mounted) return;
    await context.read<PlayerProvider>().createDeck(
      playerId: player.id,
      name: result.name,
      era: result.era,
      archetype: result.archetype,
      photoPath: result.photoPath,
    );
  }

  Future<void> _editDeck(BuildContext context, Deck deck) async {
    final result = await Navigator.of(context).push<DeckFormResult>(
      MaterialPageRoute(
        builder: (_) => DeckFormScreen(playerId: player.id, existingDeck: deck),
      ),
    );
    if (result == null || !context.mounted) return;
    final updated = deck.copyWith(
      name: result.name,
      era: result.era,
      archetype: result.archetype,
      photoPath: result.photoPath,
    );
    await context.read<PlayerProvider>().updateDeck(updated);
  }

  Future<void> _deleteDeck(BuildContext context, Deck deck) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer le deck'),
        content: Text('Supprimer "${deck.name}" ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<PlayerProvider>().deleteDeck(deck.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<PlayerProvider>(
      builder: (context, provider, _) {
        final current = provider.players.firstWhere(
          (p) => p.id == player.id,
          orElse: () => player,
        );
        return Scaffold(
          appBar: AppBar(title: Text(current.pseudo)),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  '${current.prenom} ${current.nom}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Decks',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: current.decks.isEmpty
                    ? const Center(child: Text('Aucun deck. Ajoutez-en un !'))
                    : ListView.builder(
                        itemCount: current.decks.length,
                        itemBuilder: (context, index) {
                          final deck = current.decks[index];
                          return ListTile(
                            leading: deck.photoPath != null
                                ? CircleAvatar(
                                    backgroundImage: FileImage(
                                      File(deck.photoPath!),
                                    ),
                                  )
                                : const CircleAvatar(child: Icon(Icons.style)),
                            title: Text(deck.name),
                            subtitle: Text(
                              '${deck.era.label} • ${deck.archetype}',
                            ),
                            onTap: () => _editDeck(context, deck),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _deleteDeck(context, deck),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: () => _addDeck(context),
            child: const Icon(Icons.add),
          ),
        );
      },
    );
  }
}
