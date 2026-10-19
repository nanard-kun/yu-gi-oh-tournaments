import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/enums.dart';
import '../../providers/player_provider.dart';
import '../../services/stats_service.dart';
import '../../widgets/splatoon_ratio_bar.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  final StatsService _statsService = StatsService();

  StatsScope _scope = StatsScope.global;
  TournamentFormat? _tournamentFormatFilter;

  String? _player1Id;
  String? _archetype1;
  String? _deck1;
  String? _player2Id;
  String? _archetype2;
  String? _deck2;

  bool _loading = true;
  List<MatchHistoryRecord> _records = [];
  List<OrientedMatchHistoryRecord> _filtered = [];
  List<String> _availablePlayer1Ids = [];
  List<String> _availableArchetype1 = [];
  List<String> _availableDeck1 = [];
  List<String> _availablePlayer2Ids = [];
  List<String> _availableArchetype2 = [];
  List<String> _availableDeck2 = [];
  CondensedStats _condensed = const CondensedStats(
    totalMatches: 0,
    wins: 0,
    draws: 0,
    losses: 0,
    winRate: 0,
    bestWinStreak: 0,
    worstLossStreak: 0,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final playerProvider = context.read<PlayerProvider>();
      if (playerProvider.players.isEmpty) {
        await playerProvider.loadPlayers();
      }
      if (mounted) {
        _loadRecords();
      }
    });
  }

  Future<void> _loadRecords() async {
    setState(() => _loading = true);
    final records = await _statsService.loadRecords(
      scope: _scope,
      tournamentFormatFilter: _scope == StatsScope.tournament
          ? _tournamentFormatFilter
          : null,
    );
    setState(() {
      _records = records;
      _loading = false;
    });
    _applyFilters();
  }

  void _applyFilters() {
    StatsFilter filter = StatsFilter(
      player1Id: _player1Id,
      archetype1: _archetype1,
      deck1: _deck1,
      player2Id: _player2Id,
      archetype2: _archetype2,
      deck2: _deck2,
    );

    _DropdownOptions options = _computeOptions(filter);
    for (int i = 0; i < 6; i++) {
      final normalized = _normalizeFilterWithOptions(filter, options);
      final changed =
          normalized.player1Id != filter.player1Id ||
          normalized.archetype1 != filter.archetype1 ||
          normalized.deck1 != filter.deck1 ||
          normalized.player2Id != filter.player2Id ||
          normalized.archetype2 != filter.archetype2 ||
          normalized.deck2 != filter.deck2;
      if (!changed) break;
      filter = normalized;
      options = _computeOptions(filter);
    }

    final filtered = _statsService.filterRecords(
      records: _records,
      filter: filter,
    );
    setState(() {
      _player1Id = filter.player1Id;
      _archetype1 = filter.archetype1;
      _deck1 = filter.deck1;
      _player2Id = filter.player2Id;
      _archetype2 = filter.archetype2;
      _deck2 = filter.deck2;
      _availablePlayer1Ids = options.player1Ids;
      _availableArchetype1 = options.archetype1;
      _availableDeck1 = options.deck1;
      _availablePlayer2Ids = options.player2Ids;
      _availableArchetype2 = options.archetype2;
      _availableDeck2 = options.deck2;
      _filtered = filtered;
      _condensed = _statsService.computeCondensed(filtered);
    });
  }

  String _scopeLabel(StatsScope scope) {
    switch (scope) {
      case StatsScope.global:
        return 'Globales';
      case StatsScope.friendly:
        return 'Amicales';
      case StatsScope.tournament:
        return 'Tournois';
    }
  }

  String _resultLabel(OrientedMatchHistoryRecord r) {
    if (r.base.isDraw) return 'Nul';
    return r.side1Won ? 'Victoire J1' : 'Défaite J1';
  }

  Widget _buildPlayerDropdown({
    required String label,
    required List<String> options,
    required String? value,
    required ValueChanged<String?> onChanged,
  }) {
    final playersById = {
      for (final p in context.read<PlayerProvider>().players) p.id: p.pseudo,
    };
    final sortedOptions = [...options]
      ..sort(
        (a, b) => (playersById[a] ?? '').toLowerCase().compareTo(
          (playersById[b] ?? '').toLowerCase(),
        ),
      );
    return DropdownButtonFormField<String?>(
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: [
        const DropdownMenuItem<String?>(value: null, child: Text('Tous')),
        ...sortedOptions.map(
          (id) => DropdownMenuItem<String?>(
            value: id,
            child: Text(playersById[id] ?? id),
          ),
        ),
      ],
      onChanged: onChanged,
    );
  }

  Widget _buildTextDropdown({
    required String label,
    required List<String> options,
    required String? value,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String?>(
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: [
        const DropdownMenuItem<String?>(value: null, child: Text('Tous')),
        ...([...options]
              ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())))
            .map((v) => DropdownMenuItem<String?>(value: v, child: Text(v))),
      ],
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasPrimaryFilter =
        (_player1Id ?? '').isNotEmpty ||
        (_archetype1 ?? '').isNotEmpty ||
        (_deck1 ?? '').isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistiques'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadRecords),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                SegmentedButton<StatsScope>(
                  segments: StatsScope.values
                      .map(
                        (s) => ButtonSegment(
                          value: s,
                          label: Text(_scopeLabel(s)),
                        ),
                      )
                      .toList(),
                  selected: {_scope},
                  onSelectionChanged: (selection) {
                    setState(() => _scope = selection.first);
                    _loadRecords();
                  },
                ),
                if (_scope == StatsScope.tournament) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<TournamentFormat?>(
                    initialValue: _tournamentFormatFilter,
                    decoration: const InputDecoration(
                      labelText: 'Type de tournoi',
                    ),
                    items: [
                      const DropdownMenuItem<TournamentFormat?>(
                        value: null,
                        child: Text('Tous les types'),
                      ),
                      ...TournamentFormat.values.map(
                        (f) => DropdownMenuItem<TournamentFormat?>(
                          value: f,
                          child: Text(f.label),
                        ),
                      ),
                    ],
                    onChanged: (v) {
                      setState(() => _tournamentFormatFilter = v);
                      _loadRecords();
                    },
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'Filtres J1',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                _buildPlayerDropdown(
                  label: 'Joueur 1',
                  options: _availablePlayer1Ids,
                  value: _player1Id,
                  onChanged: (v) {
                    setState(() => _player1Id = v);
                    _applyFilters();
                  },
                ),
                const SizedBox(height: 8),
                _buildTextDropdown(
                  label: 'Archétype 1',
                  options: _availableArchetype1,
                  value: _archetype1,
                  onChanged: (v) {
                    setState(() => _archetype1 = v);
                    _applyFilters();
                  },
                ),
                const SizedBox(height: 8),
                _buildTextDropdown(
                  label: 'Deck 1',
                  options: _availableDeck1,
                  value: _deck1,
                  onChanged: (v) {
                    setState(() => _deck1 = v);
                    _applyFilters();
                  },
                ),
                const SizedBox(height: 16),
                Text(
                  'Filtres J2 (adversaire)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                _buildPlayerDropdown(
                  label: 'Joueur 2',
                  options: _availablePlayer2Ids,
                  value: _player2Id,
                  onChanged: (v) {
                    setState(() => _player2Id = v);
                    _applyFilters();
                  },
                ),
                const SizedBox(height: 8),
                _buildTextDropdown(
                  label: 'Archétype 2',
                  options: _availableArchetype2,
                  value: _archetype2,
                  onChanged: (v) {
                    setState(() => _archetype2 = v);
                    _applyFilters();
                  },
                ),
                const SizedBox(height: 8),
                _buildTextDropdown(
                  label: 'Deck 2',
                  options: _availableDeck2,
                  value: _deck2,
                  onChanged: (v) {
                    setState(() => _deck2 = v);
                    _applyFilters();
                  },
                ),
                const SizedBox(height: 16),
                if (!hasPrimaryFilter)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Renseigne au moins un filtre côté J1 pour afficher les tableaux.',
                      ),
                    ),
                  )
                else ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: SplatoonRatioBar(
                        ratio: _condensed.winRate,
                        drawRatio: _condensed.totalMatches == 0
                            ? 0
                            : _condensed.draws / _condensed.totalMatches,
                        totalMatches: _condensed.totalMatches,
                        leftLabel: 'Victoires (${_condensed.wins})',
                        rightLabel: 'Défaites (${_condensed.losses})',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Tableau condensé',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columns: const [
                        DataColumn(label: Text('Joueur 1')),
                        DataColumn(label: Text('Archétype 1')),
                        DataColumn(label: Text('Deck 1')),
                        DataColumn(label: Text('Joueur 2')),
                        DataColumn(label: Text('Archétype 2')),
                        DataColumn(label: Text('Deck 2')),
                        DataColumn(label: Text('Matchs')),
                        DataColumn(label: Text('V')),
                        DataColumn(label: Text('N')),
                        DataColumn(label: Text('D')),
                        DataColumn(label: Text('Winrate')),
                        DataColumn(label: Text('Meilleure série V')),
                        DataColumn(label: Text('Pire série D')),
                      ],
                      rows: [
                        DataRow(
                          cells: [
                            DataCell(
                              Text(_labelOrDash(_playerNameFromId(_player1Id))),
                            ),
                            DataCell(Text(_labelOrDash(_archetype1))),
                            DataCell(Text(_labelOrDash(_deck1))),
                            DataCell(
                              Text(_labelOrDash(_playerNameFromId(_player2Id))),
                            ),
                            DataCell(Text(_labelOrDash(_archetype2))),
                            DataCell(Text(_labelOrDash(_deck2))),
                            DataCell(Text('${_condensed.totalMatches}')),
                            DataCell(Text('${_condensed.wins}')),
                            DataCell(Text('${_condensed.draws}')),
                            DataCell(Text('${_condensed.losses}')),
                            DataCell(
                              Text(
                                '${(_condensed.winRate * 100).toStringAsFixed(1)}%',
                              ),
                            ),
                            DataCell(Text('${_condensed.bestWinStreak}')),
                            DataCell(Text('${_condensed.worstLossStreak}')),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Tableau détaillé',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  if (_filtered.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: Text(
                          'Aucun match ne correspond à cette combinaison de filtres.',
                        ),
                      ),
                    )
                  else
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        columns: const [
                          DataColumn(label: Text('Joueur 1')),
                          DataColumn(label: Text('Archétype 1')),
                          DataColumn(label: Text('Deck 1')),
                          DataColumn(label: Text('Joueur 2')),
                          DataColumn(label: Text('Archétype 2')),
                          DataColumn(label: Text('Deck 2')),
                          DataColumn(label: Text('Résultat')),
                          DataColumn(label: Text('Score')),
                          DataColumn(label: Text('Type de partie')),
                          DataColumn(label: Text('Nom de tournoi/amical')),
                          DataColumn(label: Text('Round')),
                          DataColumn(label: Text('Type de rencontre')),
                        ],
                        rows: _filtered
                            .map(
                              (r) => DataRow(
                                cells: [
                                  DataCell(Text(r.player1)),
                                  DataCell(Text(_labelOrDash(r.archetype1))),
                                  DataCell(Text(_labelOrDash(r.deck1))),
                                  DataCell(Text(r.player2)),
                                  DataCell(Text(_labelOrDash(r.archetype2))),
                                  DataCell(Text(_labelOrDash(r.deck2))),
                                  DataCell(Text(_resultLabel(r))),
                                  DataCell(Text('${r.games1}-${r.games2}')),
                                  DataCell(Text(r.base.competitionTypeLabel)),
                                  DataCell(Text(r.base.competitionName)),
                                  DataCell(
                                    Text(r.base.roundNumber?.toString() ?? '-'),
                                  ),
                                  DataCell(Text(r.base.encounterType)),
                                ],
                              ),
                            )
                            .toList(),
                      ),
                    ),
                ],
              ],
            ),
    );
  }

  String _labelOrDash(String? value) {
    if (value == null || value.trim().isEmpty) return '-';
    return value;
  }

  String? _playerNameFromId(String? id) {
    if (id == null) return null;
    for (final p in context.read<PlayerProvider>().players) {
      if (p.id == id) return p.pseudo;
    }
    return null;
  }

  _DropdownOptions _computeOptions(StatsFilter filter) {
    final player1Ids = _collectValues(
      _orientedRecords(_withFieldNull(filter, _FilterField.player1)),
      (r) => r.player1Id,
    );
    final archetype1 = _collectValues(
      _orientedRecords(_withFieldNull(filter, _FilterField.archetype1)),
      (r) => r.archetype1,
    );
    final deck1 = _collectValues(
      _orientedRecords(_withFieldNull(filter, _FilterField.deck1)),
      (r) => r.deck1,
    );
    final player2Ids = _collectValues(
      _orientedRecords(_withFieldNull(filter, _FilterField.player2)),
      (r) => r.player2Id,
    );
    final archetype2 = _collectValues(
      _orientedRecords(_withFieldNull(filter, _FilterField.archetype2)),
      (r) => r.archetype2,
    );
    final deck2 = _collectValues(
      _orientedRecords(_withFieldNull(filter, _FilterField.deck2)),
      (r) => r.deck2,
    );
    return _DropdownOptions(
      player1Ids: player1Ids,
      archetype1: archetype1,
      deck1: deck1,
      player2Ids: player2Ids,
      archetype2: archetype2,
      deck2: deck2,
    );
  }

  StatsFilter _withFieldNull(StatsFilter filter, _FilterField field) {
    return StatsFilter(
      player1Id: field == _FilterField.player1 ? null : filter.player1Id,
      archetype1: field == _FilterField.archetype1 ? null : filter.archetype1,
      deck1: field == _FilterField.deck1 ? null : filter.deck1,
      player2Id: field == _FilterField.player2 ? null : filter.player2Id,
      archetype2: field == _FilterField.archetype2 ? null : filter.archetype2,
      deck2: field == _FilterField.deck2 ? null : filter.deck2,
    );
  }

  StatsFilter _normalizeFilterWithOptions(
    StatsFilter filter,
    _DropdownOptions options,
  ) {
    return StatsFilter(
      player1Id: _containsOrNull(options.player1Ids, filter.player1Id),
      archetype1: _containsOrNull(options.archetype1, filter.archetype1),
      deck1: _containsOrNull(options.deck1, filter.deck1),
      player2Id: _containsOrNull(options.player2Ids, filter.player2Id),
      archetype2: _containsOrNull(options.archetype2, filter.archetype2),
      deck2: _containsOrNull(options.deck2, filter.deck2),
    );
  }

  String? _containsOrNull(List<String> list, String? value) {
    if (value == null) return null;
    return list.contains(value) ? value : null;
  }

  List<String> _collectValues(
    List<OrientedMatchHistoryRecord> records,
    String Function(OrientedMatchHistoryRecord) selector,
  ) {
    final values = <String>{};
    for (final r in records) {
      final value = selector(r).trim();
      if (value.isNotEmpty) {
        values.add(value);
      }
    }
    return values.toList();
  }

  List<OrientedMatchHistoryRecord> _orientedRecords(StatsFilter filter) {
    final result = <OrientedMatchHistoryRecord>[];
    for (final record in _records) {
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
      }
      if (bAsSide1) {
        result.add(OrientedMatchHistoryRecord(base: record, side1OnA: false));
      }
    }
    return result;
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
        _normalize(filterArchetype) != _normalize(archetype)) {
      return false;
    }
    if (filterDeck != null && _normalize(filterDeck) != _normalize(deck))
      return false;
    return true;
  }

  String _normalize(String value) => value.trim().toLowerCase();
}

enum _FilterField { player1, archetype1, deck1, player2, archetype2, deck2 }

class _DropdownOptions {
  final List<String> player1Ids;
  final List<String> archetype1;
  final List<String> deck1;
  final List<String> player2Ids;
  final List<String> archetype2;
  final List<String> deck2;

  const _DropdownOptions({
    required this.player1Ids,
    required this.archetype1,
    required this.deck1,
    required this.player2Ids,
    required this.archetype2,
    required this.deck2,
  });
}
