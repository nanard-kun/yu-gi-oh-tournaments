import '../../models/participant.dart';
import '../../models/tournament.dart';
import '../../models/tournament_match.dart';

/// Résultat d'une opération de moteur de tournoi (génération de round, traitement de résultat...).
/// Regroupe toutes les mutations à persister par le service appelant.
class EngineUpdateResult {
  final List<TournamentMatch> matchesToUpdate;
  final List<TournamentMatch> matchesToCreate;
  final List<Participant> participantsToUpdate;
  final Tournament? tournamentUpdate;

  EngineUpdateResult({
    List<TournamentMatch>? matchesToUpdate,
    List<TournamentMatch>? matchesToCreate,
    List<Participant>? participantsToUpdate,
    this.tournamentUpdate,
  }) : matchesToUpdate = matchesToUpdate ?? [],
       matchesToCreate = matchesToCreate ?? [],
       participantsToUpdate = participantsToUpdate ?? [];
}
