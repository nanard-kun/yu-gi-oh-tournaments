import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class WallpaperProvider extends ChangeNotifier {
  static const String defaultWallpaper = 'assets/background/saison_1.png';
  static const String _stateFileName = 'wallpaper.json';
  static const List<String> bundledWallpapers = [
    'assets/background/saison_1.png',
    'assets/background/dad_rainette.png',
  ];

  String _selected = defaultWallpaper;
  Alignment _landscapeAlignment = Alignment.center;
  final List<String> _wallpapers = [...bundledWallpapers];
  bool _loaded = false;

  String get selected => _selected;
  Alignment get landscapeAlignment => _landscapeAlignment;
  List<String> get wallpapers => List.unmodifiable(_wallpapers);
  bool get loaded => _loaded;

  WallpaperProvider() {
    load();
  }

  Future<void> load() async {
    final directory = await getApplicationDocumentsDirectory();
    final wallpaperDirectory = Directory(p.join(directory.path, 'wallpapers'));
    await wallpaperDirectory.create(recursive: true);
    final files = await wallpaperDirectory
        .list()
        .where((entity) => entity is File)
        .where((entity) => _isImage(entity.path))
        .map((entity) => entity.path)
        .toList();
    _wallpapers
      ..clear()
      ..addAll(bundledWallpapers)
      ..addAll(files);

    final stateFile = File(p.join(directory.path, _stateFileName));
    if (await stateFile.exists()) {
      final state = jsonDecode(await stateFile.readAsString());
      final selected = state is Map ? state['selected'] as String? : null;
      final alignmentX = state is Map
          ? state['landscapeAlignmentX'] as num?
          : null;
      final alignmentY = state is Map
          ? state['landscapeAlignmentY'] as num?
          : null;
      if (selected != null && _wallpapers.contains(selected)) {
        _selected = selected;
      }
      if (alignmentX != null && alignmentY != null) {
        _landscapeAlignment = Alignment(
          alignmentX.clamp(-1.0, 1.0).toDouble(),
          alignmentY.clamp(-1.0, 1.0).toDouble(),
        );
      }
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> select(String path) async {
    if (!_wallpapers.contains(path)) return;
    _selected = path;
    await _saveSelection();
    notifyListeners();
  }

  Future<void> setLandscapeAlignment(Alignment alignment) async {
    _landscapeAlignment = Alignment(
      alignment.x.clamp(-1.0, 1.0),
      alignment.y.clamp(-1.0, 1.0),
    );
    await _saveSelection();
    notifyListeners();
  }

  Future<void> resetLandscapeAlignment() =>
      setLandscapeAlignment(Alignment.center);

  Future<void> addImage(String sourcePath) async {
    final directory = await getApplicationDocumentsDirectory();
    final wallpaperDirectory = Directory(p.join(directory.path, 'wallpapers'));
    await wallpaperDirectory.create(recursive: true);
    final extension = p.extension(sourcePath).toLowerCase();
    final fileName =
        'wallpaper_${DateTime.now().millisecondsSinceEpoch}$extension';
    final destination = p.join(wallpaperDirectory.path, fileName);
    await File(sourcePath).copy(destination);
    _wallpapers.add(destination);
    await select(destination);
  }

  Future<void> remove(String path) async {
    if (path == defaultWallpaper) return;
    await File(path).delete();
    _wallpapers.remove(path);
    if (_selected == path) {
      _selected = defaultWallpaper;
      await _saveSelection();
    }
    notifyListeners();
  }

  ImageProvider imageProvider(String path) {
    if (path.startsWith('assets/')) return AssetImage(path);
    return FileImage(File(path));
  }

  Future<void> _saveSelection() async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File(p.join(directory.path, _stateFileName));
    await file.writeAsString(
      jsonEncode({
        'selected': _selected,
        'landscapeAlignmentX': _landscapeAlignment.x,
        'landscapeAlignmentY': _landscapeAlignment.y,
      }),
    );
  }

  bool _isImage(String path) {
    final extension = p.extension(path).toLowerCase();
    return extension == '.png' ||
        extension == '.jpg' ||
        extension == '.jpeg' ||
        extension == '.webp';
  }
}
