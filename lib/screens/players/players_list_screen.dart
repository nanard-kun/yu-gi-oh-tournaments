import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/player.dart';
import '../../providers/player_provider.dart';
import 'player_detail_screen.dart';
import 'player_form_screen.dart';

/// Liste des joueurs enregistrés avec actions CRUD.
class PlayersListScreen extends StatefulWidget {
  const PlayersListScreen({super.key});

  @override
  State<PlayersListScreen> createState() => _PlayersListScreenState();
}

class _PlayersListScreenState extends State<PlayersListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PlayerProvider>().loadPlayers();
    });
  }

  Future<void> _createPlayer() async {
    final result = await Navigator.of(context).push<PlayerFormResult>(
      MaterialPageRoute(builder: (_) => const PlayerFormScreen()),
    );
    if (result == null || !mounted) return;
    await context.read<PlayerProvider>().createPlayer(
      pseudo: result.pseudo,
      nom: result.nom,
      prenom: result.prenom,
    );
  }

  Future<void> _editPlayer(Player player) async {
    final result = await Navigator.of(context).push<PlayerFormResult>(
      MaterialPageRoute(
        builder: (_) => PlayerFormScreen(
          initialPseudo: player.pseudo,
          initialNom: player.nom,
          initialPrenom: player.prenom,
        ),
      ),
    );
    if (result == null || !mounted) return;
    await context.read<PlayerProvider>().updatePlayer(
      player.copyWith(
        pseudo: result.pseudo,
        nom: result.nom,
        prenom: result.prenom,
      ),
    );
  }

  Future<void> _deletePlayer(Player player) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer le joueur'),
        content: Text('Supprimer "${player.pseudo}" et tous ses decks ?'),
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
    if (confirmed == true && mounted) {
      await context.read<PlayerProvider>().deletePlayer(player.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Joueurs')),
      body: Consumer<PlayerProvider>(
        builder: (context, provider, _) {
          if (provider.loading && provider.players.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (provider.players.isEmpty) {
            return const Center(child: Text('Aucun joueur. Ajoutez-en un !'));
          }
          return ListView.builder(
            itemCount: provider.players.length,
            itemBuilder: (context, index) {
              final player = provider.players[index];
              return ListTile(
                leading: CircleAvatar(
                  child: Text(
                    player.pseudo.isNotEmpty
                        ? player.pseudo[0].toUpperCase()
                        : '?',
                  ),
                ),
                title: Text(player.pseudo),
                subtitle: Text(
                  '${player.prenom} ${player.nom} • ${player.decks.length} deck(s)',
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PlayerDetailScreen(player: player),
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit),
                      onPressed: () => _editPlayer(player),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _deletePlayer(player),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _createPlayer,
        child: const Icon(Icons.person_add),
      ),
    );
  }
}
