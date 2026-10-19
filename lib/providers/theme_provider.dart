import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Gère le thème clair/sombre de l'application.
class ThemeProvider extends ChangeNotifier {
  static const _opacityKey = 'theme.surfaceOpacity';
  static const _textColorKey = 'theme.textColor';
  static const _surfaceColorKey = 'theme.surfaceColor';
  static const _player0ColorKey = 'theme.player0Color';
  static const _player1ColorKey = 'theme.player1Color';
  static const _themeModeKey = 'theme.mode';

  ThemeMode _themeMode = ThemeMode.system;
  double _surfaceOpacity = 0.4;
  Color? _textColor;
  Color? _surfaceColor;
  Color _player0Color = Colors.blue;
  Color _player1Color = Colors.red;

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  double get surfaceOpacity => _surfaceOpacity;
  Color? get textColor => _textColor;
  Color? get surfaceColor => _surfaceColor;
  Color playerColor(int playerIndex) =>
      playerIndex == 0 ? _player0Color : _player1Color;

  ThemeProvider() {
    load();
  }

  Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    _surfaceOpacity = preferences.getDouble(_opacityKey) ?? 0.4;
    final textColorValue = preferences.getInt(_textColorKey);
    _textColor = textColorValue == null ? null : Color(textColorValue);
    final surfaceColorValue = preferences.getInt(_surfaceColorKey);
    _surfaceColor = surfaceColorValue == null ? null : Color(surfaceColorValue);
    _player0Color = Color(
      preferences.getInt(_player0ColorKey) ?? Colors.blue.toARGB32(),
    );
    _player1Color = Color(
      preferences.getInt(_player1ColorKey) ?? Colors.red.toARGB32(),
    );
    _themeMode = switch (preferences.getString(_themeModeKey)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    notifyListeners();
  }

  void toggleTheme() {
    _themeMode = _themeMode == ThemeMode.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    _save();
  }

  void setSurfaceOpacity(double value) {
    _surfaceOpacity = value.clamp(0.15, 1.0);
    _save();
  }

  void resetSurfaceOpacity() {
    _surfaceOpacity = 0.4;
    _save();
  }

  void setTextColor(Color color) {
    if (color == _surfaceColor) return;
    _textColor = color;
    _save();
  }

  void resetTextColor() {
    _textColor = null;
    _save();
  }

  void setSurfaceColor(Color color) {
    if (color == _textColor) return;
    _surfaceColor = color;
    _save();
  }

  void resetSurfaceColor() {
    _surfaceColor = null;
    _save();
  }

  void setPlayerColor(int playerIndex, Color color) {
    if (playerIndex == 0) {
      _player0Color = color;
    } else {
      _player1Color = color;
    }
    _save();
  }

  void resetPlayerColor(int playerIndex) {
    setPlayerColor(playerIndex, playerIndex == 0 ? Colors.blue : Colors.red);
  }

  Future<void> _save() async {
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setDouble(_opacityKey, _surfaceOpacity);
    if (_textColor == null) {
      await preferences.remove(_textColorKey);
    } else {
      await preferences.setInt(_textColorKey, _textColor!.toARGB32());
    }
    if (_surfaceColor == null) {
      await preferences.remove(_surfaceColorKey);
    } else {
      await preferences.setInt(_surfaceColorKey, _surfaceColor!.toARGB32());
    }
    await preferences.setInt(_player0ColorKey, _player0Color.toARGB32());
    await preferences.setInt(_player1ColorKey, _player1Color.toARGB32());
    await preferences.setString(_themeModeKey, _themeMode.name);
  }
}
