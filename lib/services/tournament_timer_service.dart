import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'timer_notification_service.dart';

enum TimerRunState { idle, running, paused, finished }

/// État persistant d'un chronomètre de tournoi. Le décompte est calculé à partir d'une
/// heure de fin absolue ([_endTime]) plutôt que d'un compteur décrémenté à chaque tick :
/// ainsi, même si l'UI est détruite/recréée (changement d'écran) ou si l'application est
/// mise en arrière-plan (ticks manqués/throttlés par l'OS), le temps restant réel est
/// toujours recalculé correctement dès que quelque chose relit [remaining].
///
/// Les annonces vocales ("5 minutes restantes" / "Temps écoulé") sont doublées par des
/// notifications système programmées ([TimerNotificationService]) afin de rester audibles
/// même si l'application est en arrière-plan ou totalement fermée au moment du seuil (un
/// `Timer` Dart classique, lui, peut être mis en pause par l'OS dans ce cas).
class TournamentTimerController extends ChangeNotifier {
  static const Duration defaultDuration = Duration(minutes: 45);
  static const Duration lowTimeThreshold = Duration(minutes: 5);

  final String tournamentId;
  Duration configuredDuration = defaultDuration;
  DateTime? _endTime;
  Duration? _pausedRemaining;
  TimerRunState state = TimerRunState.idle;
  bool _lowTimeAnnounced = false;
  Timer? _ticker;
  final FlutterTts _tts = FlutterTts();

  TournamentTimerController(this.tournamentId) {
    _tts.setLanguage('fr-FR');
    _tts.setSpeechRate(0.45);
  }

  /// Temps restant recalculé à l'instant présent (ne dépend d'aucun compteur de tick).
  Duration get remaining {
    switch (state) {
      case TimerRunState.running:
        if (_endTime == null) return configuredDuration;
        final diff = _endTime!.difference(DateTime.now());
        return diff.isNegative ? Duration.zero : diff;
      case TimerRunState.paused:
        return _pausedRemaining ?? configuredDuration;
      case TimerRunState.finished:
        return Duration.zero;
      case TimerRunState.idle:
        return configuredDuration;
    }
  }

  void start() {
    if (state == TimerRunState.running) return;
    final base = state == TimerRunState.paused
        ? (_pausedRemaining ?? configuredDuration)
        : configuredDuration;
    if (base <= Duration.zero) return;
    _endTime = DateTime.now().add(base);
    _pausedRemaining = null;
    state = TimerRunState.running;
    _startTicker();
    TimerNotificationService.instance.scheduleForTimer(
      tournamentId: tournamentId,
      endTime: _endTime!,
    );
    notifyListeners();
  }

  void _startTicker() {
    _ticker?.cancel();
    // Le ticker ne sert qu'à rafraîchir l'UI et vérifier les seuils (voix) : le calcul
    // du temps restant reste toujours basé sur l'heure de fin absolue.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final r = remaining;
    if (r <= Duration.zero) {
      _finish();
      return;
    }
    if (!_lowTimeAnnounced && r <= lowTimeThreshold) {
      _lowTimeAnnounced = true;
      _tts.speak('5 minutes restantes');
    }
    notifyListeners();
  }

  void _finish() {
    _ticker?.cancel();
    _endTime = null;
    state = TimerRunState.finished;
    notifyListeners();
    _tts.speak('Temps écoulé');
  }

  void pause() {
    if (state != TimerRunState.running) return;
    _pausedRemaining = remaining;
    _ticker?.cancel();
    state = TimerRunState.paused;
    TimerNotificationService.instance.cancelForTimer(tournamentId);
    notifyListeners();
  }

  void resume() => start();

  /// Arrêt manuel : stoppe le décompte et revient à la durée configurée.
  void stop() {
    _ticker?.cancel();
    _endTime = null;
    _pausedRemaining = null;
    state = TimerRunState.idle;
    _lowTimeAnnounced = false;
    TimerNotificationService.instance.cancelForTimer(tournamentId);
    notifyListeners();
  }

  /// Réinitialise le temps restant à la durée configurée sans changer l'état d'exécution.
  void reset() {
    _lowTimeAnnounced = false;
    if (state == TimerRunState.running) {
      _endTime = DateTime.now().add(configuredDuration);
      TimerNotificationService.instance.scheduleForTimer(
        tournamentId: tournamentId,
        endTime: _endTime!,
      );
    } else {
      _pausedRemaining = configuredDuration;
      if (state == TimerRunState.finished) state = TimerRunState.idle;
      TimerNotificationService.instance.cancelForTimer(tournamentId);
    }
    notifyListeners();
  }

  void configure(Duration duration) {
    configuredDuration = duration;
    _lowTimeAnnounced = false;
    if (state == TimerRunState.idle || state == TimerRunState.finished) {
      _pausedRemaining = null;
    } else if (state == TimerRunState.running) {
      // Redémarre le décompte avec la nouvelle durée et reprogramme les notifications.
      _endTime = DateTime.now().add(duration);
      TimerNotificationService.instance.scheduleForTimer(
        tournamentId: tournamentId,
        endTime: _endTime!,
      );
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _tts.stop();
    TimerNotificationService.instance.cancelForTimer(tournamentId);
    super.dispose();
  }
}

/// Registre global du chronomètre unique de l'application. Il survit à la
/// destruction/recréation des écrans puisqu'il ne dépend d'aucun State de widget.
class TournamentTimerRegistry {
  TournamentTimerRegistry._();

  static final TournamentTimerController _controller =
      TournamentTimerController('application-timer');

  static TournamentTimerController forTournament(String tournamentId) =>
      _controller;

  static TournamentTimerController forDisplay(String tournamentId) =>
      _controller;

  /// Le chronomètre est partagé par toute l'application et ne doit pas être
  /// détruit lorsqu'un tournoi est supprimé.
  static void dispose(String tournamentId) {}
}
