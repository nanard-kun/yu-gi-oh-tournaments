import 'package:flutter/foundation.dart';

import '../models/enums.dart';
import '../models/friendly.dart';
import '../models/friendly_match.dart';
import '../models/friendly_participant.dart';
import '../services/friendly_service.dart';

class FriendlyProvider extends ChangeNotifier {
  final FriendlyService _service = FriendlyService();
  bool _loading = false;
  List<Friendly> _friendlies = [];

  bool get loading => _loading;
  List<Friendly> get friendlies => _friendlies;
  FriendlyService get service => _service;

  Future<void> loadFriendlies() async {
    _loading = true;
    notifyListeners();
    _friendlies = await _service.getAllFriendlies();
    _loading = false;
    notifyListeners();
  }

  Future<Friendly> createFriendly({
    required String name,
    required Era era,
    required List<FriendlyParticipantSelection> selections,
  }) async {
    final friendly = await _service.createFriendly(
      name: name,
      era: era,
      selections: selections,
    );
    await loadFriendlies();
    return friendly;
  }

  Future<List<FriendlyParticipant>> getParticipants(String friendlyId) =>
      _service.getParticipants(friendlyId);
  Future<List<FriendlyMatch>> getMatches(String friendlyId) =>
      _service.getMatches(friendlyId);
  Future<List<FriendlyStandingEntry>> getStandings(String friendlyId) =>
      _service.getStandings(friendlyId);

  Future<void> closeFriendly(Friendly friendly) async {
    await _service.closeFriendly(friendly);
    await loadFriendlies();
  }

  Future<void> deleteFriendly(String id) async {
    await _service.deleteFriendly(id);
    await loadFriendlies();
  }
}
