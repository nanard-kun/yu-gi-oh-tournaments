import 'package:flutter/material.dart';

import 'life_points_screen.dart';
import 'friendlies/friendlies_list_screen.dart';
import 'import_export_screen.dart';
import 'players/players_list_screen.dart';
import 'stats/stats_screen.dart';
import 'tournaments/tournaments_list_screen.dart';
import 'elo/dashboard_screen.dart';
import 'elo/elo_screen.dart';
import 'settings/images_screen.dart';
import 'settings/life_points_settings_screen.dart';
import 'settings/theme_screen.dart';
import 'banlist_screen.dart';

/// Écran d'accueil : navigation vers les modules principaux de l'application.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Yu-Gi-Oh Tournaments')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _MenuGroup(
            icon: Icons.sports_esports,
            title: 'Matchs',
            actions: [
              _MenuAction(
                icon: Icons.emoji_events,
                label: 'Tournois',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const TournamentsListScreen(),
                  ),
                ),
              ),
              _MenuAction(
                icon: Icons.sports_martial_arts,
                label: 'Amicaux',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const FriendliesListScreen(),
                  ),
                ),
              ),
              _MenuAction(
                icon: Icons.favorite,
                label: 'Compteur de PV',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const LifePointsScreen(
                      gameId: 'standalone-life-points',
                    ),
                  ),
                ),
              ),
            ],
          ),
          _MenuGroup(
            icon: Icons.analytics,
            title: 'Analyses',
            actions: [
              _MenuAction(
                icon: Icons.bar_chart,
                label: 'Statistiques',
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const StatsScreen())),
              ),
              _MenuAction(
                icon: Icons.military_tech,
                label: 'Classement',
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const EloScreen())),
              ),
              _MenuAction(
                icon: Icons.insights,
                label: 'Dashboard',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const DashboardScreen()),
                ),
              ),
            ],
          ),
          _MenuGroup(
            icon: Icons.info_outline,
            title: 'Informations',
            actions: [
              _MenuAction(
                icon: Icons.people,
                label: 'Gérer les joueurs',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PlayersListScreen()),
                ),
              ),
              _MenuAction(
                icon: Icons.style,
                label: 'Voir la banlist',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BanlistScreen()),
                ),
              ),
            ],
          ),
          _MenuGroup(
            icon: Icons.settings,
            title: 'Paramètres',
            actions: [
              _MenuAction(
                icon: Icons.import_export,
                label: 'Import / Export',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ImportExportScreen()),
                ),
              ),
              _MenuAction(
                icon: Icons.wallpaper,
                label: 'Images',
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const ImagesScreen())),
              ),
              _MenuAction(
                icon: Icons.palette,
                label: 'Thème',
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const ThemeScreen())),
              ),
              _MenuAction(
                icon: Icons.favorite,
                label: 'Compteur de PV',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const LifePointsSettingsScreen(),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MenuAction {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _MenuAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
}

class _MenuGroup extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<_MenuAction> actions;

  const _MenuGroup({
    required this.icon,
    required this.title,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        initiallyExpanded: true,
        leading: Icon(icon),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        children: actions
            .map(
              (action) => ListTile(
                leading: Icon(action.icon),
                title: Text(action.label),
                trailing: const Icon(Icons.chevron_right),
                onTap: action.onTap,
              ),
            )
            .toList(),
      ),
    );
  }
}
