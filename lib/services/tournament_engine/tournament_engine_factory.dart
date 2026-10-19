import '../../models/enums.dart';
import 'bracket_engine.dart';
import 'ladder_engine.dart';
import 'ligue_engine.dart';
import 'swiss_engine.dart';
import 'top_engine.dart';
import 'tournament_engine.dart';
import 'worldcup_engine.dart';

/// Fournit le moteur adapté au format d'un tournoi.
class TournamentEngineFactory {
  static final Map<TournamentFormat, TournamentEngine> _instances = {
    TournamentFormat.ligue: LigueEngine(),
    TournamentFormat.top: TopEngine(),
    TournamentFormat.bracket: BracketEngine(),
    TournamentFormat.worldCup: WorldCupEngine(),
    TournamentFormat.swiss: SwissEngine(),
    TournamentFormat.ladder: LadderEngine(),
  };

  static TournamentEngine forFormat(TournamentFormat format) =>
      _instances[format]!;
}
