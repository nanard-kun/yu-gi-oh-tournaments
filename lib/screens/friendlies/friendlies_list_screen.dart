import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/enums.dart';
import '../../models/friendly.dart';
import '../../providers/friendly_provider.dart';
import 'friendly_creation_screen.dart';
import 'friendly_detail_screen.dart';

class FriendliesListScreen extends StatefulWidget {
  const FriendliesListScreen({super.key});

  @override
  State<FriendliesListScreen> createState() => _FriendliesListScreenState();
}

class _FriendliesListScreenState extends State<FriendliesListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<FriendlyProvider>().loadFriendlies();
    });
  }

  Future<void> _deleteFriendly(Friendly f) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer l\'amical'),
        content: Text('Supprimer définitivement "${f.name}" ?'),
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
      await context.read<FriendlyProvider>().deleteFriendly(f.id);
    }
  }

  Color _statusColor(FriendlyStatus status) {
    switch (status) {
      case FriendlyStatus.active:
        return Colors.green;
      case FriendlyStatus.closed:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Amicaux')),
      body: Consumer<FriendlyProvider>(
        builder: (context, provider, _) {
          if (provider.loading && provider.friendlies.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (provider.friendlies.isEmpty) {
            return const Center(child: Text('Aucun amical. Créez-en un !'));
          }
          return ListView.builder(
            itemCount: provider.friendlies.length,
            itemBuilder: (context, index) {
              final f = provider.friendlies[index];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: _statusColor(f.status),
                    child: const Icon(
                      Icons.sports_martial_arts,
                      color: Colors.white,
                    ),
                  ),
                  title: Text(f.name),
                  subtitle: Text('${f.era.label} • ${f.status.label}'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => FriendlyDetailScreen(friendlyId: f.id),
                    ),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _deleteFriendly(f),
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const FriendlyCreationScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Nouvel amical'),
      ),
    );
  }
}
