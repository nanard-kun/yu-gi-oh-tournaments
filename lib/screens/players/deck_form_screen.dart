import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../models/deck.dart';
import '../../models/enums.dart';

/// Formulaire de création/édition d'un deck (nom, époque, archétype, photo).
class DeckFormScreen extends StatefulWidget {
  final String playerId;
  final Deck? existingDeck;

  const DeckFormScreen({super.key, required this.playerId, this.existingDeck});

  @override
  State<DeckFormScreen> createState() => _DeckFormScreenState();
}

class _DeckFormScreenState extends State<DeckFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _archetypeController;
  Era _era = Era.moderne;
  String? _photoPath;

  @override
  void initState() {
    super.initState();
    final d = widget.existingDeck;
    _nameController = TextEditingController(text: d?.name ?? '');
    _archetypeController = TextEditingController(text: d?.archetype ?? '');
    _era = d?.era ?? Era.moderne;
    _photoPath = d?.photoPath;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _archetypeController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Prendre une photo'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choisir dans la galerie'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    try {
      final picker = ImagePicker();
      final XFile? picked = await picker.pickImage(
        source: source,
        imageQuality: 85,
      );
      if (picked == null) return;

      // Copie le fichier dans le répertoire persistant de l'application.
      final docsDir = await getApplicationDocumentsDirectory();
      final decksDir = Directory(
        p.join(docsDir.path, 'yugioh_tournaments', 'deck_photos'),
      );
      await decksDir.create(recursive: true);
      final fileName =
          '${DateTime.now().millisecondsSinceEpoch}_${p.basename(picked.path)}';
      final destPath = p.join(decksDir.path, fileName);
      await File(picked.path).copy(destPath);

      setState(() => _photoPath = destPath);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Impossible de récupérer la photo: $e')),
        );
      }
    }
  }

  Future<void> _showPhotoViewer() async {
    if (_photoPath == null) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(
              minScale: 0.5,
              maxScale: 4,
              child: Image.file(
                File(_photoPath!),
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const SizedBox(
                  height: 220,
                  child: Center(child: Text('Photo indisponible')),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton.filled(
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onPhotoTap() async {
    if (_photoPath == null) {
      await _pickPhoto();
      return;
    }

    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.visibility),
              title: const Text('Voir la photo'),
              onTap: () => Navigator.of(ctx).pop('view'),
            ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Modifier la photo'),
              onTap: () => Navigator.of(ctx).pop('edit'),
            ),
          ],
        ),
      ),
    );

    if (action == 'view') {
      await _showPhotoViewer();
    } else if (action == 'edit') {
      await _pickPhoto();
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      DeckFormResult(
        name: _nameController.text.trim(),
        era: _era,
        archetype: _archetypeController.text.trim(),
        photoPath: _photoPath,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existingDeck == null ? 'Nouveau deck' : 'Modifier le deck',
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              GestureDetector(
                onTap: _onPhotoTap,
                child: Container(
                  height: 180,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: _photoPath == null
                      ? const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add_a_photo, size: 40),
                              Text('Ajouter une photo du deck'),
                            ],
                          ),
                        )
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            File(_photoPath!),
                            fit: BoxFit.cover,
                            width: double.infinity,
                            errorBuilder: (context, error, stackTrace) =>
                                const Center(child: Text('Photo indisponible')),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Nom du deck'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Nom requis' : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<Era>(
                initialValue: _era,
                decoration: const InputDecoration(labelText: 'Époque'),
                items: Era.values
                    .map(
                      (e) => DropdownMenuItem(value: e, child: Text(e.label)),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _era = v ?? _era),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _archetypeController,
                decoration: const InputDecoration(labelText: 'Archétype'),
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

/// Résultat renvoyé par le formulaire de deck.
class DeckFormResult {
  final String name;
  final Era era;
  final String archetype;
  final String? photoPath;
  DeckFormResult({
    required this.name,
    required this.era,
    required this.archetype,
    this.photoPath,
  });
}
