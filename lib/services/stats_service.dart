import '../models/deck.dart';
import '../models/enums.dart';
import '../repositories/friendly_repository.dart';
import '../repositories/player_repository.dart';
import '../repositories/tournament_repository.dart';

enum StatsScope { global, friendly, tournament }

class StatsFilter {
  final String? player1Id;
  final String? archetype1;
  final String? deck1;
  final String? player2Id;
  final String? archetype2;
  final String? deck2;

  const StatsFilter({
    this.player1Id,
    this.archetype1,
    this.deck1,
    this.player2Id,
    this.archetype2,
    this.deck2,
  });

  bool get hasPrimaryFilter =>
      _isFilled(player1Id) || _isFilled(archetype1) || _isFilled(deck1);

  static bool _isFilled(String? value) =>
      value != null && value.trim().isNotEmpty;
}

class MatchHistoryRecord {
  final String id;
  final DateTime playedAt;
  final String playerAId;
  final String playerA;
  final String archetypeA;
  final String deckA;
  final String playerBId;
  final String playerB;
  final String archetypeB;
  final String deckB;
  final bool isDraw;
  final String? winnerPlayerId;
  final int gamesA;
  final int gamesB;
  final bool isFriendly;
  final TournamentFormat? tournamentFormat;
  final String competitionTypeLabel;
  final String competitionName;
  final int? roundNumber;
  final String encounterType;

  MatchHistoryRecord({
    required this.id,
    required this.playedAt,
    required this.playerAId,
    required this.playerA,
    required this.archetypeA,
    required this.deckA,
    required this.playerBId,
    required this.playerB,
    required this.archetypeB,
    required this.deckB,
    required this.isDraw,
    required this.winnerPlayerId,
    required this.gamesA,
    required this.gamesB,
    required this.isFriendly,
    required this.tournamentFormat,
    required this.competitionTypeLabel,
    required this.competitionName,
    required this.roundNumber,
    required this.encounterType,
  });
}

class OrientedMatchHistoryRecord {
  final MatchHistoryRecord base;
  final bool side1OnA;

  OrientedMatchHistoryRecord({required this.base, required this.side1OnA});

  String get player1Id => side1OnA ? base.playerAId : base.playerBId;
  String get player1 => side1OnA ? base.playerA : base.playerB;
  String get archetype1 => side1OnA ? base.archetypeA : base.archetypeB;
  String get deck1 => side1OnA ? base.deckA : base.deckB;

  String get player2Id => side1OnA ? base.playerBId : base.playerAId;
  String get player2 => side1OnA ? base.playerB : base.playerA;
  String get archetype2 => side1OnA ? base.archetypeB : base.archetypeA;
  String get deck2 => side1OnA ? base.deckB : base.deckA;

  int get games1 => side1OnA ? base.gamesA : base.gamesB;
  int get games2 => side1OnA ? base.gamesB : base.gamesA;

  bool get side1Won =>
      !base.isDraw &&
      base.winnerPlayerId != null &&
      base.winnerPlayerId == player1Id;
  bool get side1Lost =>
      !base.isDraw &&
      base.winnerPlayerId != null &&
      base.winnerPlayerId == player2Id;
}

class CondensedStats {
  final int totalMatches;
  final int wins;
  final int draws;
  final int losses;
  final double winRate;
  final int bestWinStreak;
  final int worstLossStreak;

  const CondensedStats({
    required this.totalMatches,
    required this.wins,
    required this.draws,
    required this.losses,
    required this.winRate,
    required this.bestWinStreak,
    required this.worstLossStreak,
  });
}

class StatsService {
  final TournamentRepository _tournamentRepo = TournamentRepository();
  final FriendlyRepository _friendlyRepo = FriendlyRepository();
  final PlayerRepository _playerRepo = PlayerRepository();

  Future<List<MatchHistoryRecord>> loadRecords({
    required StatsScope scope,
    TournamentFormat? tournamentFormatFilter,
  }) async {
    final players = await _playerRepo.getAllPlayers();
    final playerById = {for (final p in players) p.id: p};
    final deckById = <String, Deck>{};
    for (final p in players) {
      for (final d in p.decks) {
        deckById[d.id] = d;
      }
    }

    final records = <MatchHistoryRecord>[];
    if (scope == StatsScope.global || scope == StatsScope.tournament) {
      final tournaments = await _tournamentRepo.getAllTournaments();
      for (final tournament in tournaments) {
        if (tournamentFormatFilter != null &&
            tournament.format != tournamentFormatFilter) {
          continue;
        }
        final participants = await _tournamentRepo.getParticipants(
          tournament.id,
        );
        final matches = await _tournamentRepo.getMatches(tournament.id);
        final participantById = {for (final p in participants) p.id: p};

        for (final m in matches) {
          if (m.status != MatchStatus.completed ||
              m.participantAId == null ||
              m.participantBId == null) {
            continue;
          }
          final pa = participantById[m.participantAId!];
          final pb = participantById[m.participantBId!];
          if (pa == null || pb == null) continue;

          final playerA = playerById[pa.playerId];
          final playerB = playerById[pb.playerId];
          if (playerA == null || playerB == null) continue;

          final deckA = pa.deckId != null ? deckById[pa.deckId!] : null;
          final deckB = pb.deckId != null ? deckById[pb.deckId!] : null;
          final winnerParticipantId = m.winnerParticipantId;
          final winnerPlayerId = winnerParticipantId == pa.id
              ? playerA.id
              : winnerParticipantId == pb.id
              ? playerB.id
              : null;

          records.add(
            MatchHistoryRecord(
              id: m.id,
              playedAt: m.completedAt ?? m.createdAt,
              playerAId: playerA.id,
              playerA: playerA.pseudo,
              archetypeA: _safe(deckA?.archetype),
              deckA: _safe(deckA?.name, fallback: _safe(pa.adHocDeckName)),
              playerBId: playerB.id,
              playerB: playerB.pseudo,
              archetypeB: _safe(deckB?.archetype),
              deckB: _safe(deckB?.name, fallback: _safe(pb.adHocDeckName)),
              isDraw: m.isDraw,
              winnerPlayerId: winnerPlayerId,
              gamesA: m.gamesWonA,
              gamesB: m.gamesWonB,
              isFriendly: false,
              tournamentFormat: tournament.format,
              competitionTypeLabel: tournament.format.label,
              competitionName: tournament.name,
              roundNumber: m.roundNumber,
              encounterType: m.stageLabel.isEmpty
                  ? 'Round ${m.roundNumber}'
                  : m.stageLabel,
            ),
          );
        }
      }
    }

    if (scope == StatsScope.global || scope == StatsScope.friendly) {
      final friendlies = await _friendlyRepo.getAllFriendlies();
      for (final friendly in friendlies) {
        final participants = await _friendlyRepo.getParticipants(friendly.id);
        final participantById = {for (final p in participants) p.id: p};
        final matches = await _friendlyRepo.getMatches(friendly.id);
        for (final m in matches) {
          final pa = participantById[m.participantAId];
          final pb = participantById[m.participantBId];
          if (pa == null || pb == null) continue;

          final playerA = playerById[pa.playerId];
          final playerB = playerById[pb.playerId];
          if (playerA == null || playerB == null) continue;

          final deckAId = m.deckAId ?? pa.deckId;
          final deckBId = m.deckBId ?? pb.deckId;
          final deckA = deckAId != null ? deckById[deckAId] : null;
          final deckB = deckBId != null ? deckById[deckBId] : null;
          final winnerPlayerId = m.winnerParticipantId == pa.id
              ? playerA.id
              : m.winnerParticipantId == pb.id
              ? playerB.id
              : null;

          records.add(
            MatchHistoryRecord(
              id: m.id,
              playedAt: m.createdAt,
              playerAId: playerA.id,
              playerA: playerA.pseudo,
              archetypeA: _safe(deckA?.archetype),
              deckA: _safe(deckA?.name, fallback: _safe(pa.adHocDeckName)),
              playerBId: playerB.id,
              playerB: playerB.pseudo,
              archetypeB: _safe(deckB?.archetype),
              deckB: _safe(deckB?.name, fallback: _safe(pb.adHocDeckName)),
              isDraw: m.isDraw,
              winnerPlayerId: winnerPlayerId,
              gamesA: m.gamesWonA,
              gamesB: m.gamesWonB,
              isFriendly: true,
              tournamentFormat: null,
              competitionTypeLabel: 'Amical',
              competitionName: friendly.name,
              roundNumber: null,
              encounterType: m.encounterType,
            ),
          );
        }
      }
    }

    records.sort((a, b) => a.playedAt.compareTo(b.playedAt));
    return records;
  }

  List<String> distinctArchetypes(List<MatchHistoryRecord> records) {
    final values = {
      for (final r in records) ...[r.archetypeA, r.archetypeB],
    }.where((v) => v.trim().isNotEmpty).toList();
    values.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return values;
  }

  List<String> distinctDecks(List<MatchHistoryRecord> records) {
    final values = {
      for (final r in records) ...[r.deckA, r.deckB],
    }.where((v) => v.trim().isNotEmpty).toList();
    values.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return values;
  }

  List<OrientedMatchHistoryRecord> filterRecords({
    required List<MatchHistoryRecord> records,
    required StatsFilter filter,
  }) {
    if (!filter.hasPrimaryFilter) return [];
    final result = <OrientedMatchHistoryRecord>[];

    for (final record in records) {
      final aAsSide1 =
          _matchesSide(
            playerId: record.playerAId,
            archetype: record.archetypeA,
            deck: record.deckA,
            filterPlayerId: filter.player1Id,
            filterArchetype: filter.archetype1,
            filterDeck: filter.deck1,
          ) &&
          _matchesSide(
            playerId: record.playerBId,
            archetype: record.archetypeB,
            deck: record.deckB,
            filterPlayerId: filter.player2Id,
            filterArchetype: filter.archetype2,
            filterDeck: filter.deck2,
          );

      final bAsSide1 =
          _matchesSide(
            playerId: record.playerBId,
            archetype: record.archetypeB,
            deck: record.deckB,
            filterPlayerId: filter.player1Id,
            filterArchetype: filter.archetype1,
            filterDeck: filter.deck1,
          ) &&
          _matchesSide(
            playerId: record.playerAId,
            archetype: record.archetypeA,
            deck: record.deckA,
            filterPlayerId: filter.player2Id,
            filterArchetype: filter.archetype2,
            filterDeck: filter.deck2,
          );

      if (aAsSide1) {
        result.add(OrientedMatchHistoryRecord(base: record, side1OnA: true));
      } else if (bAsSide1) {
        result.add(OrientedMatchHistoryRecord(base: record, side1OnA: false));
      }
    }
    return result;
  }

  CondensedStats computeCondensed(List<OrientedMatchHistoryRecord> records) {
    if (records.isEmpty) {
      return const CondensedStats(
        totalMatches: 0,
        wins: 0,
        draws: 0,
        losses: 0,
        winRate: 0,
        bestWinStreak: 0,
        worstLossStreak: 0,
      );
    }

    int wins = 0;
    int draws = 0;
    int losses = 0;
    int currentWinStreak = 0;
    int currentLossStreak = 0;
    int bestWinStreak = 0;
    int worstLossStreak = 0;

    for (final r in records) {
      if (r.base.isDraw) {
        draws++;
        currentWinStreak = 0;
        currentLossStreak = 0;
      } else if (r.side1Won) {
        wins++;
        currentWinStreak++;
        currentLossStreak = 0;
        if (currentWinStreak > bestWinStreak) bestWinStreak = currentWinStreak;
      } else if (r.side1Lost) {
        losses++;
        currentLossStreak++;
        currentWinStreak = 0;
        if (currentLossStreak > worstLossStreak)
          worstLossStreak = currentLossStreak;
      }
    }

    final total = wins + draws + losses;
    return CondensedStats(
      totalMatches: total,
      wins: wins,
      draws: draws,
      losses: losses,
      winRate: total == 0 ? 0 : wins / total,
      bestWinStreak: bestWinStreak,
      worstLossStreak: worstLossStreak,
    );
  }

  bool _matchesSide({
    required String playerId,
    required String archetype,
    required String deck,
    required String? filterPlayerId,
    required String? filterArchetype,
    required String? filterDeck,
  }) {
    if (filterPlayerId != null && filterPlayerId != playerId) return false;
    if (filterArchetype != null &&
        _normalize(filterArchetype) != _normalize(archetype))
      return false;
    if (filterDeck != null && _normalize(filterDeck) != _normalize(deck))
      return false;
    return true;
  }

  String _safe(String? value, {String fallback = ''}) {
    final trimmed = (value ?? '').trim();
    return trimmed.isEmpty ? fallback : trimmed;
  }

  String _normalize(String value) => value.trim().toLowerCase();
}
