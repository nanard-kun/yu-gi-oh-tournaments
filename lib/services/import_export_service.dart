import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:flutter/services.dart';

import '../db/database_helper.dart';
import '../models/deck.dart';
import '../models/participant.dart';
import '../models/player.dart';
import '../models/friendly.dart';
import '../models/friendly_match.dart';
import '../models/friendly_participant.dart';
import '../models/tournament.dart';
import '../models/tournament_match.dart';
import '../repositories/friendly_repository.dart';
import '../repositories/player_repository.dart';
import '../repositories/tournament_repository.dart';

/// Export/Import complet des données de l'application au format JSON,
/// pour transférer les données d'un appareil/installation à un autre.
class ImportExportService {
  final PlayerRepository _playerRepo = PlayerRepository();
  final TournamentRepository _tournamentRepo = TournamentRepository();
  final FriendlyRepository _friendlyRepo = FriendlyRepository();
  static const MethodChannel _exportChannel = MethodChannel(
    'yugioh_tournaments/export',
  );

  static const int currentSchemaVersion = 3;

  /// Construit l'export JSON complet (joueurs, decks, tournois, participants, matchs).
  Future<Map<String, dynamic>> buildExportJson() async {
    final players = await _playerRepo.getAllPlayers();
    final tournaments = await _tournamentRepo.getAllTournaments();

    final List<Map<String, dynamic>> playerMaps = [];
    final List<Map<String, dynamic>> deckMaps = [];
    for (final player in players) {
      playerMaps.add(player.toMap());
      for (final deck in player.decks) {
        deckMaps.add(deck.toMap());
      }
    }

    final List<Map<String, dynamic>> tournamentMaps = [];
    final List<Map<String, dynamic>> participantMaps = [];
    final List<Map<String, dynamic>> matchMaps = [];
    for (final tournament in tournaments) {
      tournamentMaps.add(tournament.toMap());
      final participants = await _tournamentRepo.getParticipants(tournament.id);
      for (final p in participants) {
        participantMaps.add(p.toMap());
      }
      final matches = await _tournamentRepo.getMatches(tournament.id);
      for (final m in matches) {
        matchMaps.add(m.toMap());
      }
    }
    final friendlies = await _friendlyRepo.getAllFriendlies();
    final List<Map<String, dynamic>> friendlyMaps = [];
    final List<Map<String, dynamic>> friendlyParticipantMaps = [];
    final List<Map<String, dynamic>> friendlyMatchMaps = [];
    for (final friendly in friendlies) {
      friendlyMaps.add(friendly.toMap());
      final participants = await _friendlyRepo.getParticipants(friendly.id);
      for (final p in participants) {
        friendlyParticipantMaps.add(p.toMap());
      }
      final matches = await _friendlyRepo.getMatches(friendly.id);
      for (final m in matches) {
        friendlyMatchMaps.add(m.toMap());
      }
    }

    return {
      'schemaVersion': currentSchemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'players': playerMaps,
      'decks': deckMaps,
      'tournaments': tournamentMaps,
      'participants': participantMaps,
      'matches': matchMaps,
      'friendlies': friendlyMaps,
      'friendlyParticipants': friendlyParticipantMaps,
      'friendlyMatches': friendlyMatchMaps,
    };
  }

  /// Exporte les données vers un fichier JSON et retourne son chemin.
  Future<String> exportToFile() async {
    final json = await buildExportJson();
    final docsDir = await getApplicationDocumentsDirectory();
    final exportDir = Directory(
      p.join(docsDir.path, 'yugioh_tournaments', 'exports'),
    );
    await exportDir.create(recursive: true);
    final fileName = 'export_${DateTime.now().millisecondsSinceEpoch}.json';
    final file = File(p.join(exportDir.path, fileName));
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(json));
    return file.path;
  }

  /// Exporte les données vers le dossier Téléchargements si disponible.
  /// En cas d'indisponibilité, fallback vers le dossier interne de l'application.
  Future<String> exportToDownloadsFile() async {
    final json = await buildExportJson();
    final fileName = 'export_${DateTime.now().millisecondsSinceEpoch}.json';
    final content = const JsonEncoder.withIndent('  ').convert(json);

    if (Platform.isAndroid) {
      final uri = await _exportChannel.invokeMethod<String>(
        'saveJsonToDownloads',
        <String, dynamic>{'fileName': fileName, 'content': content},
      );
      if (uri == null || uri.trim().isEmpty) {
        throw Exception('Écriture dans Téléchargements impossible.');
      }
      return uri;
    }

    final downloadsDir = await getDownloadsDirectory();
    if (downloadsDir != null) {
      final file = File(p.join(downloadsDir.path, fileName));
      await file.parent.create(recursive: true);
      await file.writeAsString(content);
      return file.path;
    }

    return exportToFile();
  }

  /// Importe des données depuis un fichier JSON. Si [wipeExisting] est vrai, toutes les
  /// données existantes sont supprimées avant l'import (remplacement total). Sinon, les
  /// données sont fusionnées (ajoutées) — attention aux doublons d'ID en cas de ré-import
  /// du même export.
  Future<void> importFromFile(String path, {bool wipeExisting = false}) async {
    final file = File(path);
    final content = await file.readAsString();
    final Map<String, dynamic> json =
        jsonDecode(content) as Map<String, dynamic>;
    await importFromJson(json, wipeExisting: wipeExisting);
  }

  Future<void> importFromJson(
    Map<String, dynamic> json, {
    bool wipeExisting = false,
  }) async {
    if (wipeExisting) {
      await DatabaseHelper.instance.wipeAllData();
    }

    final players = (json['players'] as List<dynamic>? ?? [])
        .map((m) => Player.fromMap(m as Map<String, dynamic>))
        .toList();
    for (final player in players) {
      await _playerRepo.savePlayer(player);
    }

    final decks = (json['decks'] as List<dynamic>? ?? [])
        .map((m) => Deck.fromMap(m as Map<String, dynamic>))
        .toList();
    for (final deck in decks) {
      await _playerRepo.saveDeck(deck);
    }

    final tournaments = (json['tournaments'] as List<dynamic>? ?? [])
        .map((m) => Tournament.fromMap(m as Map<String, dynamic>))
        .toList();
    for (final tournament in tournaments) {
      await _tournamentRepo.saveTournament(tournament);
    }

    final participants = (json['participants'] as List<dynamic>? ?? [])
        .map((m) => Participant.fromMap(m as Map<String, dynamic>))
        .toList();
    if (participants.isNotEmpty)
      await _tournamentRepo.saveParticipants(participants);

    final matches = (json['matches'] as List<dynamic>? ?? [])
        .map((m) => TournamentMatch.fromMap(m as Map<String, dynamic>))
        .toList();
    if (matches.isNotEmpty) await _tournamentRepo.saveMatches(matches);

    final friendlies = (json['friendlies'] as List<dynamic>? ?? [])
        .map((m) => Friendly.fromMap(m as Map<String, dynamic>))
        .toList();
    for (final friendly in friendlies) {
      await _friendlyRepo.saveFriendly(friendly);
    }

    final friendlyParticipants =
        (json['friendlyParticipants'] as List<dynamic>? ?? [])
            .map((m) => FriendlyParticipant.fromMap(m as Map<String, dynamic>))
            .toList();
    if (friendlyParticipants.isNotEmpty)
      await _friendlyRepo.saveParticipants(friendlyParticipants);

    final friendlyMatches = (json['friendlyMatches'] as List<dynamic>? ?? [])
        .map((m) => FriendlyMatch.fromMap(m as Map<String, dynamic>))
        .toList();
    for (final match in friendlyMatches) {
      await _friendlyRepo.saveMatch(match);
    }
  }
}
