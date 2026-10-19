import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LifePointsSettingsProvider extends ChangeNotifier {
  static const _faceToFacePortraitKey = 'lifePoints.faceToFacePortrait';

  bool _faceToFacePortrait = false;

  bool get faceToFacePortrait => _faceToFacePortrait;

  LifePointsSettingsProvider() {
    load();
  }

  Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    _faceToFacePortrait = preferences.getBool(_faceToFacePortraitKey) ?? false;
    notifyListeners();
  }

  Future<void> setFaceToFacePortrait(bool value) async {
    _faceToFacePortrait = value;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_faceToFacePortraitKey, value);
  }
}
