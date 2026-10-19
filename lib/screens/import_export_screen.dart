import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../services/import_export_service.dart';

/// Écran d'export/import des données de l'application (backup / transfert entre appareils).
class ImportExportScreen extends StatefulWidget {
  const ImportExportScreen({super.key});

  @override
  State<ImportExportScreen> createState() => _ImportExportScreenState();
}

class _ImportExportScreenState extends State<ImportExportScreen> {
  final ImportExportService _service = ImportExportService();
  bool _busy = false;
  String? _lastMessage;

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final path = await _service.exportToDownloadsFile();
      setState(
        () => _lastMessage = 'Fichier exporté dans Téléchargements : $path',
      );
    } catch (e) {
      setState(() => _lastMessage = 'Erreur export: $e');
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _import({required bool wipeExisting}) async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result == null || result.files.single.path == null) return;

    setState(() => _busy = true);
    try {
      await _service.importFromFile(
        result.files.single.path!,
        wipeExisting: wipeExisting,
      );
      setState(() => _lastMessage = 'Import réussi.');
    } catch (e) {
      setState(() => _lastMessage = 'Erreur import: $e');
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _confirmImport() async {
    final choice = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Importer des données'),
        content: const Text(
          'Voulez-vous fusionner ces données avec les données existantes, ou tout remplacer ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Fusionner'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Tout remplacer'),
          ),
        ],
      ),
    );
    if (choice == null) return;
    await _import(wipeExisting: choice);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Import / Export')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Exportez toutes vos données (joueurs, decks, tournois, matchs) dans un fichier JSON '
              'dans le dossier Téléchargements du téléphone, ou importez un fichier précédemment exporté.',
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _busy ? null : _export,
              icon: const Icon(Icons.upload_file),
              label: const Text('Exporter les données'),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _busy ? null : _confirmImport,
              icon: const Icon(Icons.download),
              label: const Text('Importer des données'),
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(top: 24),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_lastMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: Text(_lastMessage!),
              ),
          ],
        ),
      ),
    );
  }
}
