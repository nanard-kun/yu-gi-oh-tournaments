import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/enums.dart';
import '../../models/tournament.dart';
import '../../providers/tournament_provider.dart';
import 'tournament_creation_screen.dart';
import 'tournament_detail_screen.dart';

/// Liste de tous les tournois (actifs, en pause, clôturés), gérables simultanément.
class TournamentsListScreen extends StatefulWidget {
  const TournamentsListScreen({super.key});

  @override
  State<TournamentsListScreen> createState() => _TournamentsListScreenState();
}

class _TournamentsListScreenState extends State<TournamentsListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TournamentProvider>().loadTournaments();
    });
  }

  Future<void> _deleteTournament(Tournament t) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer le tournoi'),
        content: Text('Supprimer définitivement "${t.name}" ?'),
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
      await context.read<TournamentProvider>().deleteTournament(t.id);
    }
  }

  Color _statusColor(TournamentStatus status) {
    switch (status) {
      case TournamentStatus.active:
        return Colors.green;
      case TournamentStatus.paused:
        return Colors.orange;
      case TournamentStatus.closed:
        return Colors.grey;
      case TournamentStatus.setup:
        return Colors.blue;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tournois')),
      body: Consumer<TournamentProvider>(
        builder: (context, provider, _) {
          if (provider.loading && provider.tournaments.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (provider.tournaments.isEmpty) {
            return const Center(child: Text('Aucun tournoi. Créez-en un !'));
          }
          return ListView.builder(
            itemCount: provider.tournaments.length,
            itemBuilder: (context, index) {
              final t = provider.tournaments[index];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: _statusColor(t.status),
                    child: const Icon(Icons.emoji_events, color: Colors.white),
                  ),
                  title: Text(t.name),
                  subtitle: Text(
                    '${t.format.label} • ${t.era.label} • ${t.status.label}',
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          TournamentDetailScreen(tournamentId: t.id),
                    ),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _deleteTournament(t),
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const TournamentCreationScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Nouveau tournoi'),
      ),
    );
  }
}
