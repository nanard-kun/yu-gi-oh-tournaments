import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../providers/wallpaper_provider.dart';

enum _GalleryMode { large, medium, small, names }

class ImagesScreen extends StatefulWidget {
  const ImagesScreen({super.key});

  @override
  State<ImagesScreen> createState() => _ImagesScreenState();
}

class _ImagesScreenState extends State<ImagesScreen> {
  _GalleryMode _mode = _GalleryMode.medium;

  @override
  Widget build(BuildContext context) {
    final wallpaper = context.watch<WallpaperProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Images'),
        actions: [
          PopupMenuButton<_GalleryMode>(
            tooltip: 'Affichage',
            initialValue: _mode,
            onSelected: (mode) => setState(() => _mode = mode),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: _GalleryMode.large,
                child: Text('Grandes images'),
              ),
              PopupMenuItem(
                value: _GalleryMode.medium,
                child: Text('Images moyennes'),
              ),
              PopupMenuItem(
                value: _GalleryMode.small,
                child: Text('Petites images'),
              ),
              PopupMenuItem(
                value: _GalleryMode.names,
                child: Text('Liste de noms'),
              ),
            ],
            icon: const Icon(Icons.view_module),
          ),
        ],
      ),
      body: !wallpaper.loaded
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      onPressed: () => _importImage(context),
                      icon: const Icon(Icons.add_photo_alternate),
                      label: const Text('Importer une image'),
                    ),
                  ),
                ),
                Expanded(
                  child: _mode == _GalleryMode.names
                      ? _nameList(wallpaper)
                      : _imageGrid(wallpaper),
                ),
              ],
            ),
    );
  }

  Widget _imageGrid(WallpaperProvider wallpaper) {
    final orientation = MediaQuery.orientationOf(context);
    final columns = switch (_mode) {
      _GalleryMode.large => orientation == Orientation.portrait ? 1 : 2,
      _GalleryMode.medium => orientation == Orientation.portrait ? 2 : 3,
      _GalleryMode.small => orientation == Orientation.portrait ? 3 : 5,
      _GalleryMode.names => 1,
    };
    final aspectRatio = switch (_mode) {
      _GalleryMode.large => 1.25,
      _GalleryMode.medium => 1.1,
      _GalleryMode.small => 1.0,
      _GalleryMode.names => 1.0,
    };
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: aspectRatio,
      ),
      itemCount: wallpaper.wallpapers.length,
      itemBuilder: (_, index) => _ImageTile(
        path: wallpaper.wallpapers[index],
        compact: _mode == _GalleryMode.small,
        onOpen: () => _openPreview(wallpaper, index),
      ),
    );
  }

  Widget _nameList(WallpaperProvider wallpaper) => ListView.builder(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    itemCount: wallpaper.wallpapers.length,
    itemBuilder: (_, index) {
      final path = wallpaper.wallpapers[index];
      return Card(
        child: ListTile(
          leading: const Icon(Icons.image_outlined),
          title: Text(_displayName(path)),
          subtitle: Text(
            path.startsWith('assets/') ? 'Image intégrée' : 'Image importée',
          ),
          onTap: () => _openPreview(wallpaper, index),
        ),
      );
    },
  );

  String _displayName(String path) =>
      path.startsWith('assets/') ? p.basename(path) : p.basename(path);

  void _openPreview(WallpaperProvider wallpaper, int index) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _ImagePreviewScreen(
          paths: wallpaper.wallpapers,
          initialIndex: index,
        ),
      ),
    );
  }

  Future<void> _importImage(BuildContext context) async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['png', 'jpg', 'jpeg', 'webp'],
    );
    final path = result?.files.single.path;
    if (path == null || !context.mounted) return;
    await context.read<WallpaperProvider>().addImage(path);
  }
}

class _ImageTile extends StatelessWidget {
  final String path;
  final bool compact;
  final VoidCallback onOpen;

  const _ImageTile({
    required this.path,
    required this.compact,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final wallpaper = context.watch<WallpaperProvider>();
    final selected = wallpaper.selected == path;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image(
              image: wallpaper.imageProvider(path),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  const Center(child: Text('Image indisponible')),
            ),
            if (selected)
              const Positioned(
                top: 6,
                right: 6,
                child: CircleAvatar(
                  radius: 13,
                  child: Icon(Icons.check, size: 16),
                ),
              ),
            if (!compact)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ColoredBox(
                  color: Colors.black54,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Text(
                      p.basename(path),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ImagePreviewScreen extends StatefulWidget {
  final List<String> paths;
  final int initialIndex;

  const _ImagePreviewScreen({required this.paths, required this.initialIndex});

  @override
  State<_ImagePreviewScreen> createState() => _ImagePreviewScreenState();
}

class _ImagePreviewScreenState extends State<_ImagePreviewScreen> {
  late final PageController _pageController;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _pageController = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wallpaper = context.watch<WallpaperProvider>();
    final path = widget.paths[_index];
    final selected = wallpaper.selected == path;
    return Scaffold(
      appBar: AppBar(title: Text('${_index + 1} / ${widget.paths.length}')),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: widget.paths.length,
              onPageChanged: (index) => setState(() => _index = index),
              itemBuilder: (_, index) => InteractiveViewer(
                minScale: 0.5,
                maxScale: 5,
                child: Center(
                  child: Image(
                    image: wallpaper.imageProvider(widget.paths[index]),
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) =>
                        const Center(child: Text('Image indisponible')),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: selected ? null : () => wallpaper.select(path),
                    icon: const Icon(Icons.wallpaper),
                    label: Text(selected ? 'Fond actuel' : 'Utiliser'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _download(context, path),
                    icon: const Icon(Icons.download),
                    label: const Text('Télécharger'),
                  ),
                  if (!path.startsWith('assets/'))
                    IconButton(
                      tooltip: 'Supprimer',
                      onPressed: () => _removeCurrent(context, wallpaper, path),
                      icon: const Icon(Icons.delete_outline),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _removeCurrent(
    BuildContext context,
    WallpaperProvider wallpaper,
    String path,
  ) async {
    await wallpaper.remove(path);
    if (!context.mounted || widget.paths.isEmpty) return;
    if (_index >= widget.paths.length) {
      setState(() => _index = widget.paths.length - 1);
    } else {
      setState(() {});
    }
  }

  Future<void> _download(BuildContext context, String path) async {
    try {
      final bytes = path.startsWith('assets/')
          ? (await rootBundle.load(path)).buffer.asUint8List()
          : await File(path).readAsBytes();
      final extension = p.extension(path).replaceFirst('.', '');
      await FilePicker.saveFile(
        fileName: 'yugi_wallpaper.$extension',
        bytes: bytes,
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Téléchargement impossible : $error')),
      );
    }
  }
}
