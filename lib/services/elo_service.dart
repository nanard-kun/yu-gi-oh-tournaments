import 'dart:math';

import '../models/enums.dart';
import '../models/player.dart';
import '../models/tournament.dart';
import '../models/tournament_match.dart';
import '../repositories/player_repository.dart';
import '../repositories/tournament_repository.dart';

class EloPoint {
  final int tournamentNumber;
  final String? tournamentId;
  final String? matchId;
  final String label;
  final int elo;
  const EloPoint({
    required this.tournamentNumber,
    required this.tournamentId,
    required this.matchId,
    required this.label,
    required this.elo,
  });
}

class EloRanking {
  final String playerId;
  final String pseudo;
  final int elo;
  final int matches;
  final int wins;
  final int losses;
  final int draws;
  final int eloGain;
  final int currentWinStreak;
  final int bestWinStreak;
  final List<EloPoint> history;

  const EloRanking({
    required this.playerId,
    required this.pseudo,
    required this.elo,
    required this.matches,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.eloGain,
    required this.currentWinStreak,
    required this.bestWinStreak,
    required this.history,
  });

  double get winRate => matches == 0 ? 0 : wins / matches;
}

class EloService {
  final TournamentRepository _tournamentRepository = TournamentRepository();
  final PlayerRepository _playerRepository = PlayerRepository();

  Future<List<EloRanking>> rankings({int? season, Era? era}) async {
    final data = await _calculate();
    final ratings = <String, _MutableRating>{};
    for (final player in data.players) {
      ratings[player.id] = _MutableRating(player);
    }
    for (final match in data.matches) {
      if (season != null && match.date.year != season) continue;
      if (era != null && match.tournament.era != era) continue;
      _apply(match, ratings);
    }
    final result = ratings.values
        .where((r) => r.matches > 0 || season == null)
        .map((r) => r.toRanking())
        .toList();
    result.sort((a, b) => b.elo.compareTo(a.elo));
    return result;
  }

  Future<List<int>> seasons() async {
    final data = await _calculate();
    return {
      ...data.matches.map((m) => m.date.year),
      DateTime.now().year,
    }.toList()..sort((a, b) => b.compareTo(a));
  }

  Future<List<Era>> eras() async {
    final data = await _calculate();
    return data.matches.map((m) => m.tournament.era).toSet().toList()
      ..sort((a, b) => a.index.compareTo(b.index));
  }

  Future<EloRanking?> playerRanking({
    required String playerId,
    int? season,
    Era? era,
  }) async {
    final all = await rankings(season: season, era: era);
    for (final ranking in all) {
      if (ranking.playerId == playerId) return ranking;
    }
    return null;
  }

  Future<_EloData> _calculate() async {
    final players = await _playerRepository.getAllPlayers();
    final tournaments = await _tournamentRepository.getAllTournaments();
    final records = <_EloMatch>[];
    var tournamentNumber = 0;
    tournaments.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    for (final tournament in tournaments) {
      tournamentNumber++;
      final participants = await _tournamentRepository.getParticipants(
        tournament.id,
      );
      final byParticipant = {for (final p in participants) p.id: p.playerId};
      final matches = await _tournamentRepository.getMatches(tournament.id);
      for (final match in matches) {
        if (match.status != MatchStatus.completed ||
            match.participantAId == null ||
            match.participantBId == null ||
            match.isBye) {
          continue;
        }
        final playerA = byParticipant[match.participantAId!];
        final playerB = byParticipant[match.participantBId!];
        if (playerA == null || playerB == null || playerA == playerB) continue;
        records.add(
          _EloMatch(
            tournament: tournament,
            match: match,
            playerAId: playerA,
            playerBId: playerB,
            date: match.completedAt ?? match.createdAt,
            tournamentNumber: tournamentNumber,
          ),
        );
      }
    }
    records.sort((a, b) => a.date.compareTo(b.date));
    return _EloData(players: players, matches: records);
  }

  void _apply(_EloMatch match, Map<String, _MutableRating> ratings) {
    final a = ratings[match.playerAId];
    final b = ratings[match.playerBId];
    if (a == null || b == null) return;
    final oldA = a.elo;
    final oldB = b.elo;
    final expectedA = 1 / (1 + pow(10, (oldB - oldA) / 400));
    final expectedB = 1 - expectedA;
    final scoreA = match.match.isDraw
        ? 0.5
        : match.match.winnerParticipantId == match.match.participantAId
        ? 1.0
        : 0.0;
    final scoreB = 1 - scoreA;
    final deltaA = (a.k * (scoreA - expectedA)).round();
    final deltaB = (b.k * (scoreB - expectedB)).round();
    a.elo += deltaA;
    b.elo += deltaB;
    a.matches++;
    b.matches++;
    a.eloGain += deltaA;
    b.eloGain += deltaB;
    if (scoreA == 1) {
      a.wins++;
      a.currentStreak++;
      a.bestStreak = max(a.bestStreak, a.currentStreak);
      b.losses++;
      b.currentStreak = 0;
    } else if (scoreB == 1) {
      b.wins++;
      b.currentStreak++;
      b.bestStreak = max(b.bestStreak, b.currentStreak);
      a.losses++;
      a.currentStreak = 0;
    } else {
      a.draws++;
      b.draws++;
      a.currentStreak = 0;
      b.currentStreak = 0;
    }
    final label =
        '${match.tournament.name}\n${match.match.stageLabel.isEmpty ? 'Match ${match.match.position + 1}' : match.match.stageLabel}';
    a.history.add(
      EloPoint(
        tournamentNumber: match.tournamentNumber,
        tournamentId: match.tournament.id,
        matchId: match.match.id,
        label: label,
        elo: a.elo,
      ),
    );
    b.history.add(
      EloPoint(
        tournamentNumber: match.tournamentNumber,
        tournamentId: match.tournament.id,
        matchId: match.match.id,
        label: label,
        elo: b.elo,
      ),
    );
  }
}

class _EloData {
  final List<Player> players;
  final List<_EloMatch> matches;
  const _EloData({required this.players, required this.matches});
}

class _EloMatch {
  final Tournament tournament;
  final TournamentMatch match;
  final String playerAId;
  final String playerBId;
  final DateTime date;
  final int tournamentNumber;
  const _EloMatch({
    required this.tournament,
    required this.match,
    required this.playerAId,
    required this.playerBId,
    required this.date,
    required this.tournamentNumber,
  });
}

class _MutableRating {
  final Player player;
  int elo = 1000;
  int matches = 0;
  int wins = 0;
  int losses = 0;
  int draws = 0;
  int eloGain = 0;
  int currentStreak = 0;
  int bestStreak = 0;
  final List<EloPoint> history = [];

  _MutableRating(this.player) {
    history.add(
      const EloPoint(
        tournamentNumber: 0,
        tournamentId: null,
        matchId: null,
        label: 'Départ',
        elo: 1000,
      ),
    );
  }

  int get k => elo <= 1200
      ? 40
      : elo <= 2000
      ? 20
      : 10;

  EloRanking toRanking() => EloRanking(
    playerId: player.id,
    pseudo: player.pseudo,
    elo: elo,
    matches: matches,
    wins: wins,
    losses: losses,
    draws: draws,
    eloGain: eloGain,
    currentWinStreak: currentStreak,
    bestWinStreak: bestStreak,
    history: List.unmodifiable(history),
  );
}
