import '../../models/enums.dart';
import '../../models/participant.dart';
import '../../models/standing_entry.dart';
import '../../models/tournament.dart';
import '../../models/tournament_match.dart';
import 'engine_result.dart';

/// Interface commune à tous les moteurs de format de tournoi.
abstract class TournamentEngine {
  /// Génère les matchs de départ (schedule complet pour Ligue, round 1 pour les autres formats).
  List<TournamentMatch> generateInitialMatches(
    Tournament tournament,
    List<Participant> participants,
  );

  /// Traite le résultat saisi pour un match et retourne les mutations à appliquer
  /// (mise à jour du match, génération éventuelle du round suivant, mise à jour des participants...).
  EngineUpdateResult reportResult({
    required Tournament tournament,
    required List<Participant> participants,
    required List<TournamentMatch> allMatches,
    required TournamentMatch match,
    required int gamesA,
    required int gamesB,
    bool isDraw = false,
  });

  /// Calcule le classement courant.
  List<StandingEntry> computeStandings(
    Tournament tournament,
    List<Participant> participants,
    List<TournamentMatch> matches,
  );

  /// Indique si le tournoi est arrivé à son terme (tous les matchs joués / vainqueur déterminé).
  bool isTournamentComplete(
    Tournament tournament,
    List<TournamentMatch> matches,
  );
}

/// Fonctions partagées entre moteurs (round-robin, tie-break...).
class EngineCommon {
  /// Calcule un classement de round-robin (utilisé par Ligue et par les poules de Coupe du monde)
  /// à partir des matchs déjà joués entre les [participants] fournis.
  static List<StandingEntry> roundRobinStandings(
    List<Participant> participants,
    List<TournamentMatch> matches,
  ) {
    final Map<String, StandingEntry> entries = {
      for (final p in participants) p.id: StandingEntry(participantId: p.id),
    };

    for (final m in matches) {
      if (m.status != MatchStatus.completed) continue;
      final aId = m.participantAId;
      final bId = m.participantBId;
      if (aId == null || bId == null) continue; // bye ignoré du classement
      final a = entries[aId];
      final b = entries[bId];
      if (a == null || b == null) continue;

      a.gamesWon += m.gamesWonA;
      a.gamesLost += m.gamesWonB;
      b.gamesWon += m.gamesWonB;
      b.gamesLost += m.gamesWonA;

      if (m.isDraw) {
        a.matchDraws++;
        b.matchDraws++;
        a.points += 1;
        b.points += 1;
      } else if (m.winnerParticipantId == aId) {
        a.matchWins++;
        b.matchLosses++;
        a.points += 3;
      } else if (m.winnerParticipantId == bId) {
        b.matchWins++;
        a.matchLosses++;
        b.points += 3;
      }
    }

    final list = entries.values.toList();

    // Tri : 1) points, 2) manches gagnées (nombre de victoires sur les manches),
    // 3) confrontation directe entre joueurs à égalité, 4) inchangé.
    list.sort((a, b) {
      if (b.points != a.points) return b.points.compareTo(a.points);
      if (b.gamesWon != a.gamesWon) return b.gamesWon.compareTo(a.gamesWon);
      final headToHead = _headToHeadCompare(
        a.participantId,
        b.participantId,
        matches,
      );
      if (headToHead != 0) return headToHead;
      return 0;
    });

    for (int i = 0; i < list.length; i++) {
      list[i].rank = i + 1;
    }
    return list;
  }

  /// Compare deux participants à égalité sur base de leur confrontation directe.
  /// Retourne <0 si a doit être classé avant b, >0 sinon, 0 si indéterminé.
  static int _headToHeadCompare(
    String aId,
    String bId,
    List<TournamentMatch> matches,
  ) {
    int aPoints = 0;
    int bPoints = 0;
    for (final m in matches) {
      if (m.status != MatchStatus.completed) continue;
      final isDirect =
          (m.participantAId == aId && m.participantBId == bId) ||
          (m.participantAId == bId && m.participantBId == aId);
      if (!isDirect) continue;
      if (m.isDraw) {
        aPoints += 1;
        bPoints += 1;
      } else if (m.winnerParticipantId == aId) {
        aPoints += 3;
      } else if (m.winnerParticipantId == bId) {
        bPoints += 3;
      }
    }
    return bPoints.compareTo(aPoints);
  }
}
