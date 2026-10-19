import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/life_points_settings_provider.dart';

class LifePointsSettingsScreen extends StatelessWidget {
  const LifePointsSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<LifePointsSettingsProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Compteur de PV')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: SwitchListTile(
              title: const Text('Mode portrait face-à-face'),
              subtitle: const Text(
                'Joueur 2 en haut, retourné à 180°. Joueur 1 reste en bas, '
                'lisible côté téléphone.',
              ),
              value: settings.faceToFacePortrait,
              onChanged: settings.setFaceToFacePortrait,
            ),
          ),
        ],
      ),
    );
  }
}
