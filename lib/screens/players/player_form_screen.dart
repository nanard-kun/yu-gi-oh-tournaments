import 'package:flutter/material.dart';

/// Formulaire de création/édition d'un joueur (pseudo, nom, prénom).
class PlayerFormScreen extends StatefulWidget {
  final String? initialPseudo;
  final String? initialNom;
  final String? initialPrenom;

  const PlayerFormScreen({
    super.key,
    this.initialPseudo,
    this.initialNom,
    this.initialPrenom,
  });

  @override
  State<PlayerFormScreen> createState() => _PlayerFormScreenState();
}

class _PlayerFormScreenState extends State<PlayerFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _pseudoController;
  late final TextEditingController _nomController;
  late final TextEditingController _prenomController;

  @override
  void initState() {
    super.initState();
    _pseudoController = TextEditingController(text: widget.initialPseudo ?? '');
    _nomController = TextEditingController(text: widget.initialNom ?? '');
    _prenomController = TextEditingController(text: widget.initialPrenom ?? '');
  }

  @override
  void dispose() {
    _pseudoController.dispose();
    _nomController.dispose();
    _prenomController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      PlayerFormResult(
        pseudo: _pseudoController.text.trim(),
        nom: _nomController.text.trim(),
        prenom: _prenomController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.initialPseudo != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Modifier le joueur' : 'Nouveau joueur'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: _pseudoController,
                decoration: const InputDecoration(labelText: 'Pseudo'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Pseudo requis' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nomController,
                decoration: const InputDecoration(labelText: 'Nom'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Nom requis' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _prenomController,
                decoration: const InputDecoration(labelText: 'Prénom'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Prénom requis' : null,
              ),
              const SizedBox(height: 24),
              FilledButton(onPressed: _save, child: const Text('Enregistrer')),
            ],
          ),
        ),
      ),
    );
  }
}

/// Résultat renvoyé par le formulaire joueur.
class PlayerFormResult {
  final String pseudo;
  final String nom;
  final String prenom;
  PlayerFormResult({
    required this.pseudo,
    required this.nom,
    required this.prenom,
  });
}
