import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Programme deux notifications système ("5 minutes restantes" et "Temps écoulé") qui se
/// déclenchent à des instants précis, y compris lorsque l'application est en arrière-plan
/// ou totalement fermée. Contrairement à un `Timer` Dart (mis en pause par l'OS quand l'app
/// n'est plus au premier plan), une notification programmée via l'OS (AlarmManager côté
/// Android) reste fiable.
///
/// Pour obtenir une véritable voix (et non un simple bip), les deux phrases sont
/// synthétisées une seule fois via le moteur TTS du téléphone et enregistrées comme
/// fichiers audio (`timer_audio/*.wav`), puis utilisées comme "son" de la notification.
class TimerNotificationService {
  TimerNotificationService._();
  static final TimerNotificationService instance = TimerNotificationService._();

  static const _exportChannel = MethodChannel('yugioh_tournaments/export');
  static const _channelId = 'tournament_timer';
  static const _channelName = 'Chronomètre de tournoi';
  static const _channelDescription =
      'Annonces vocales du chronomètre de tournoi (5 minutes restantes / temps écoulé)';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  String? _fiveMinAudioPath;
  String? _finishedAudioPath;
  String? _fiveMinContentUri;
  String? _finishedContentUri;

  Future<void> init() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);
    await _plugin.initialize(settings: initSettings);

    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.requestNotificationsPermission();
    await androidImpl?.requestExactAlarmsPermission();

    try {
      await _ensureAudioFiles();
    } catch (_) {
      // Si la synthèse audio échoue (moteur TTS indisponible...), on se rabat plus bas
      // sur le son de notification par défaut plutôt que de bloquer le timer.
    }

    _initialized = true;
  }

  Future<void> _ensureAudioFiles() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final audioDir = Directory('${docsDir.path}/timer_audio');
    if (!await audioDir.exists()) {
      await audioDir.create(recursive: true);
    }
    _fiveMinAudioPath = '${audioDir.path}/five_minutes_left.wav';
    _finishedAudioPath = '${audioDir.path}/time_up.wav';

    final fiveMinFile = File(_fiveMinAudioPath!);
    final finishedFile = File(_finishedAudioPath!);

    if (!await fiveMinFile.exists() || !await finishedFile.exists()) {
      final tts = FlutterTts();
      await tts.setLanguage('fr-FR');
      await tts.setSpeechRate(0.45);
      await tts.awaitSynthCompletion(true);
      if (!await fiveMinFile.exists()) {
        await tts.synthesizeToFile(
          '5 minutes restantes',
          _fiveMinAudioPath!,
          true,
        );
      }
      if (!await finishedFile.exists()) {
        await tts.synthesizeToFile('Temps écoulé', _finishedAudioPath!, true);
      }
    }

    if (Platform.isAndroid) {
      _fiveMinContentUri = await _contentUriFor(_fiveMinAudioPath!);
      _finishedContentUri = await _contentUriFor(_finishedAudioPath!);
    }
  }

  Future<String?> _contentUriFor(String path) async {
    try {
      return await _exportChannel.invokeMethod<String>(
        'contentUriForFile',
        {'path': path},
      );
    } catch (_) {
      return null;
    }
  }

  int _fiveMinNotifId(String tournamentId) =>
      ('5min-$tournamentId').hashCode & 0x7fffffff;
  int _finishedNotifId(String tournamentId) =>
      ('end-$tournamentId').hashCode & 0x7fffffff;

  AndroidNotificationDetails _androidDetails(String? contentUri) {
    return AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      sound: contentUri != null
          ? UriAndroidNotificationSound(contentUri)
          : null,
      audioAttributesUsage: AudioAttributesUsage.notification,
    );
  }

  /// Programme les deux notifications ("5 minutes restantes" et "Temps écoulé") pour un
  /// timer se terminant à [endTime]. Annule d'abord toute notification déjà programmée
  /// pour ce tournoi (relance/pause/reprise) afin d'éviter les doublons.
  Future<void> scheduleForTimer({
    required String tournamentId,
    required DateTime endTime,
  }) async {
    if (!_initialized) return;
    await cancelForTimer(tournamentId);

    final now = DateTime.now();
    final fiveMinBefore = endTime.subtract(const Duration(minutes: 5));

    if (fiveMinBefore.isAfter(now)) {
      await _scheduleAt(
        id: _fiveMinNotifId(tournamentId),
        title: 'Chronomètre',
        body: '5 minutes restantes',
        at: fiveMinBefore,
        contentUri: _fiveMinContentUri,
      );
    }
    if (endTime.isAfter(now)) {
      await _scheduleAt(
        id: _finishedNotifId(tournamentId),
        title: 'Chronomètre',
        body: 'Temps écoulé',
        at: endTime,
        contentUri: _finishedContentUri,
      );
    }
  }

  Future<void> _scheduleAt({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    required String? contentUri,
  }) async {
    // `tz.TZDateTime.from` sur une base UTC conserve l'instant absolu représenté par
    // `at` (qui contient déjà le bon décalage local) : inutile de détecter le fuseau
    // horaire du device pour un déclenchement ponctuel à quelques minutes d'écart.
    final scheduled = tz.TZDateTime.from(at, tz.UTC);
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduled,
      notificationDetails: NotificationDetails(
        android: _androidDetails(contentUri),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  /// Annule les notifications programmées pour ce tournoi (arrêt manuel, pause, reset).
  Future<void> cancelForTimer(String tournamentId) async {
    if (!_initialized) return;
    await _plugin.cancel(id: _fiveMinNotifId(tournamentId));
    await _plugin.cancel(id: _finishedNotifId(tournamentId));
  }
}
