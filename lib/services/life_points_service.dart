import 'dart:math';

import 'package:flutter/foundation.dart';

class LifePointChange {
  final int playerIndex;
  final int before;
  final int after;
  final String description;
  final DateTime at;

  LifePointChange({
    required this.playerIndex,
    required this.before,
    required this.after,
    required this.description,
    DateTime? at,
  }) : at = at ?? DateTime.now();
}

class LifePointsController extends ChangeNotifier {
  static const int initialLifePoints = 8000;

  final String gameId;
  final List<String> names = ['duelliste 1', 'duelliste 2'];
  final List<int> lifePoints = [initialLifePoints, initialLifePoints];
  final List<int> roundsWon = [0, 0];
  final List<int?> roundResults = [];
  final List<LifePointChange> history = [];
  final List<List<LifePointChange>> completedRoundHistories = [];
  final Random _random = Random();

  LifePointsController(this.gameId);

  void setName(int index, String value) {
    final name = value.trim();
    if (name.isEmpty) return;
    names[index] = name;
    notifyListeners();
  }

  void change(int index, int delta, {String? description}) {
    if (delta == 0) return;
    final before = lifePoints[index];
    final after = max(0, before + delta);
    if (after == before) return;
    lifePoints[index] = after;
    history.add(
      LifePointChange(
        playerIndex: index,
        before: before,
        after: after,
        description:
            description ??
            (delta > 0 ? '+$delta PV' : '${delta.toString()} PV'),
      ),
    );
    notifyListeners();
  }

  void divideByTwo(int index) {
    final before = lifePoints[index];
    final after = before ~/ 2;
    if (before == after) return;
    lifePoints[index] = after;
    history.add(
      LifePointChange(
        playerIndex: index,
        before: before,
        after: after,
        description: '$before ÷ 2 = $after PV',
      ),
    );
    notifyListeners();
  }

  void multiplyByTwo(int index) {
    final before = lifePoints[index];
    final after = before * 2;
    lifePoints[index] = after;
    history.add(
      LifePointChange(
        playerIndex: index,
        before: before,
        after: after,
        description: '$before × 2 = $after PV',
      ),
    );
    notifyListeners();
  }

  void resetRound({bool archiveHistory = true}) {
    if (archiveHistory && history.isNotEmpty) {
      completedRoundHistories.add(List.unmodifiable(List.of(history)));
    }
    lifePoints
      ..[0] = initialLifePoints
      ..[1] = initialLifePoints;
    history.clear();
    notifyListeners();
  }

  void recordRound({int? winnerIndex}) {
    roundResults.add(winnerIndex);
    if (winnerIndex != null) roundsWon[winnerIndex]++;
    notifyListeners();
  }

  void resetMatchScore() {
    roundsWon[0] = 0;
    roundsWon[1] = 0;
    roundResults.clear();
    completedRoundHistories.clear();
    notifyListeners();
  }

  void undo() {
    if (history.isEmpty) return;
    final last = history.removeLast();
    lifePoints[last.playerIndex] = last.before;
    notifyListeners();
  }

  int rollDie() => _random.nextInt(6) + 1;
  bool tossCoin() => _random.nextBool();
}

class LifePointsRegistry {
  LifePointsRegistry._();

  static final Map<String, LifePointsController> _controllers = {};

  static LifePointsController forGame(String gameId) =>
      _controllers.putIfAbsent(gameId, () => LifePointsController(gameId));
}
