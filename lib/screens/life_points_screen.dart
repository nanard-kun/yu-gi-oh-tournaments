import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/life_points_settings_provider.dart';
import '../providers/theme_provider.dart';
import '../services/life_points_service.dart';
import '../widgets/tournament_timer_bar.dart';

enum _MatchEndType { draw, abandonPlayer0, abandonPlayer1 }

enum _ResetRoundChoice { player0, player1, draw, cancel, reset }

enum _FaceToFaceLayoutSlot { playerTwo, controls, playerOne }

class _FaceToFaceLayoutDelegate extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final childConstraints = BoxConstraints.tightFor(width: size.width);
    final playerTwoSize = layoutChild(
      _FaceToFaceLayoutSlot.playerTwo,
      childConstraints,
    );
    final controlsSize = layoutChild(
      _FaceToFaceLayoutSlot.controls,
      childConstraints,
    );
    final playerOneSize = layoutChild(
      _FaceToFaceLayoutSlot.playerOne,
      childConstraints,
    );

    positionChild(
      _FaceToFaceLayoutSlot.playerTwo,
      Offset(0, size.height * 0.25 - playerTwoSize.height / 2),
    );
    positionChild(
      _FaceToFaceLayoutSlot.controls,
      Offset(0, (size.height - controlsSize.height) / 2),
    );
    positionChild(
      _FaceToFaceLayoutSlot.playerOne,
      Offset(0, size.height * 0.75 - playerOneSize.height / 2),
    );
  }

  @override
  bool shouldRelayout(covariant _FaceToFaceLayoutDelegate oldDelegate) => false;
}

class LifePointsScreen extends StatefulWidget {
  final String gameId;

  const LifePointsScreen({super.key, required this.gameId});

  @override
  State<LifePointsScreen> createState() => _LifePointsScreenState();
}

Widget _rotatableDialog(ValueNotifier<bool> rotation, Widget child) =>
    ValueListenableBuilder<bool>(
      valueListenable: rotation,
      builder: (_, rotated, _) =>
          Transform.rotate(angle: rotated ? math.pi : 0, child: child),
    );

Widget _dialogRotationButton(ValueNotifier<bool> rotation) =>
    ValueListenableBuilder<bool>(
      valueListenable: rotation,
      builder: (context, rotated, _) => IconButton(
        tooltip: rotated ? 'Remettre à l’endroit' : 'Retourner à 180°',
        onPressed: () => rotation.value = !rotated,
        icon: const Icon(Icons.screen_rotation),
      ),
    );

class _LifePointsScreenState extends State<LifePointsScreen> {
  late final LifePointsController _controller;
  bool _showTimer = false;
  bool _showQuickActions = false;
  bool _showTools = false;
  bool _quickAdditionMode = false;
  final Set<int> _announcedDefeats = {};
  bool _matchEnded = false;
  bool _pendingVictory = false;

  @override
  void initState() {
    super.initState();
    _controller = LifePointsRegistry.forGame(widget.gameId)
      ..addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkVictory());
  }

  @override
  void dispose() {
    _controller.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    _checkVictory();
    if (mounted) setState(() {});
  }

  void _checkVictory() {
    for (var loser = 0; loser < _controller.lifePoints.length; loser++) {
      if (!_matchEnded &&
          !_pendingVictory &&
          _controller.lifePoints[loser] == 0 &&
          !_announcedDefeats.contains(loser)) {
        _announcedDefeats.add(loser);
        _matchEnded = true;
        _pendingVictory = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _controller.lifePoints[loser] == 0) {
            _confirmVictory(loser);
          }
        });
        break;
      } else if (_controller.lifePoints[loser] > 0) {
        _announcedDefeats.remove(loser);
      }
    }
  }

  Future<void> _confirmVictory(int loser) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text('Victoire de ${_controller.names[1 - loser]}'),
        content: const Text('Confirmer la victoire ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed == true) {
      _controller.recordRound(winnerIndex: 1 - loser);
      _resetRound();
    } else {
      _controller.undo();
      _announcedDefeats.remove(loser);
      _pendingVictory = false;
      _matchEnded = false;
      setState(() {});
    }
  }

  Future<void> _confirmMatchEnd(_MatchEndType type) async {
    final label = switch (type) {
      _MatchEndType.draw => 'Match nul',
      _MatchEndType.abandonPlayer0 => 'Victoire de ${_controller.names[1]}',
      _MatchEndType.abandonPlayer1 => 'Victoire de ${_controller.names[0]}',
    };
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmer la fin du match'),
        content: Text(label),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _matchEnded = true;
    _pendingVictory = false;
    if (type != _MatchEndType.draw) {
      final winner = type == _MatchEndType.abandonPlayer0 ? 1 : 0;
      final loser = 1 - winner;
      _controller.change(
        loser,
        -_controller.lifePoints[loser],
        description: 'Abandon : PV remis à 0',
      );
      _controller.recordRound(winnerIndex: winner);
    } else {
      for (var player = 0; player < _controller.lifePoints.length; player++) {
        _controller.change(
          player,
          -_controller.lifePoints[player],
          description: 'Match nul : PV remis à 0',
        );
      }
      _controller.recordRound();
    }
    _resetRound();
  }

  Future<void> _editName(int index) async {
    final input = TextEditingController(text: _controller.names[index]);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pseudo du joueur'),
        content: TextField(
          controller: input,
          autofocus: true,
          onSubmitted: (_) => Navigator.pop(ctx, input.text),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, input.text),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
    if (name != null) _controller.setName(index, name);
  }

  Future<void> _confirmReset() async {
    if (_controller.lifePoints.any((points) => points == 0)) {
      _resetRound();
      return;
    }

    final choice = await showDialog<_ResetRoundChoice>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Terminer la manche ?'),
        content: const Text(
          'Les PV ne sont pas à zéro. Comment enregistrer cette manche ?',
        ),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        actions: [
          SizedBox(
            width: double.infinity,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () =>
                            Navigator.pop(ctx, _ResetRoundChoice.player0),
                        child: Text(
                          'Victoire ${_controller.names[0]}',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    Expanded(
                      child: TextButton(
                        onPressed: () =>
                            Navigator.pop(ctx, _ResetRoundChoice.draw),
                        child: const Text('Nul'),
                      ),
                    ),
                    Expanded(
                      child: TextButton(
                        onPressed: () =>
                            Navigator.pop(ctx, _ResetRoundChoice.player1),
                        child: Text(
                          'Victoire ${_controller.names[1]}',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        autofocus: true,
                        onPressed: () =>
                            Navigator.pop(ctx, _ResetRoundChoice.cancel),
                        child: const Text('Annuler'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () =>
                            Navigator.pop(ctx, _ResetRoundChoice.reset),
                        child: const Text('Réinitialisation'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (!mounted || choice == null || choice == _ResetRoundChoice.cancel) {
      return;
    }
    if (choice != _ResetRoundChoice.reset) {
      _controller.recordRound(
        winnerIndex: switch (choice) {
          _ResetRoundChoice.player0 => 0,
          _ResetRoundChoice.player1 => 1,
          _ResetRoundChoice.draw => null,
          _ => null,
        },
      );
    }
    _resetRound(archiveHistory: choice != _ResetRoundChoice.reset);
  }

  void _resetRound({bool archiveHistory = true}) {
    _announcedDefeats.clear();
    _matchEnded = false;
    _pendingVictory = false;
    _controller.resetRound(archiveHistory: archiveHistory);
  }

  Future<void> _openCalculator(int index) async {
    await showDialog<void>(
      context: context,
      builder: (_) =>
          _LifePointCalculator(controller: _controller, playerIndex: index),
    );
  }

  Future<void> _confirmResetScore() async {
    if (_controller.roundResults.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Réinitialiser le score ?'),
        content: const Text(
          'Le compteur de manches, les pastilles et l’historique des manches '
          'terminées seront supprimés.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Réinitialiser'),
          ),
        ],
      ),
    );
    if (confirmed == true) _controller.resetMatchScore();
  }

  Future<void> _openHistory() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Historique du match'),
        content: SizedBox(
          width: 460,
          child:
              _controller.completedRoundHistories.isEmpty &&
                  _controller.history.isEmpty
              ? const Text('Aucun changement de PV.')
              : ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 420),
                  child: SingleChildScrollView(
                    child: Table(
                      border: TableBorder.all(
                        color: Theme.of(context).dividerColor,
                      ),
                      columnWidths: const {
                        0: FlexColumnWidth(),
                        1: FlexColumnWidth(),
                      },
                      children: [
                        TableRow(
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                          ),
                          children: [
                            _historyTableCell(
                              _controller.names[0],
                              isHeader: true,
                            ),
                            _historyTableCell(
                              _controller.names[1],
                              isHeader: true,
                            ),
                          ],
                        ),
                        ..._historyRows(),
                      ],
                    ),
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  List<TableRow> _historyRows() {
    final rounds = [
      ..._controller.completedRoundHistories,
      if (_controller.history.isNotEmpty) _controller.history,
    ];
    return [
      for (var index = 0; index < rounds.length; index++) ...[
        TableRow(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.secondaryContainer,
          ),
          children: [
            _historyTableCell('Manche ${index + 1}', isHeader: true),
            _historyTableCell('Manche ${index + 1}', isHeader: true),
          ],
        ),
        for (final change in rounds[index])
          TableRow(
            children: [
              change.playerIndex == 0
                  ? _historyChangeCell(change)
                  : _historyTableCell(''),
              change.playerIndex == 1
                  ? _historyChangeCell(change)
                  : _historyTableCell(''),
            ],
          ),
      ],
    ];
  }

  Widget _historyTableCell(String text, {bool isHeader = false}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: isHeader ? const TextStyle(fontWeight: FontWeight.bold) : null,
    ),
  );

  Widget _historyChangeCell(LifePointChange change) {
    final delta = change.after - change.before;
    final signedDelta = delta > 0 ? '+$delta' : '$delta';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: signedDelta,
              style: TextStyle(
                color: delta > 0 ? Colors.green : Colors.red,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            TextSpan(text: ' → ${change.after}'),
          ],
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Future<void> _showRandom(bool die) async {
    final result = die ? _controller.rollDie() : _controller.tossCoin();
    await showDialog<void>(
      context: context,
      builder: (_) => _RandomResultDialog(
        die: die,
        result: result,
        dieColor:
            Colors.primaries[math.Random().nextInt(Colors.primaries.length)],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final portrait = MediaQuery.orientationOf(context) == Orientation.portrait;
    final faceToFacePortrait =
        portrait &&
        context.watch<LifePointsSettingsProvider>().faceToFacePortrait;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Points de vie'),
        actions: [
          _visibilityButton(
            icon: _showTimer ? Icons.timer : Icons.timer_off,
            tooltip: 'Afficher/masquer le chronomètre',
            visible: _showTimer,
            onPressed: () => setState(() => _showTimer = !_showTimer),
          ),
          _visibilityButton(
            icon: _showQuickActions ? Icons.flash_on : Icons.flash_off,
            tooltip: 'Afficher/masquer les calculs rapides',
            visible: _showQuickActions,
            onPressed: () =>
                setState(() => _showQuickActions = !_showQuickActions),
          ),
          _visibilityButton(
            icon: _showTools ? Icons.build : Icons.build_outlined,
            tooltip: 'Afficher/masquer les outils',
            visible: _showTools,
            onPressed: () => setState(() => _showTools = !_showTools),
          ),
        ],
      ),
      body: Column(
        children: [
          if (!portrait && (_showTimer || _showTools))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_showTimer)
                    Expanded(
                      child: SizedBox(
                        height: 56,
                        child: TournamentTimerBar(tournamentId: widget.gameId),
                      ),
                    ),
                  if (_showTimer && _showTools) const SizedBox(width: 12),
                  if (_showTools)
                    Expanded(
                      child: SizedBox(
                        height: 56,
                        child: _toolsSection(compact: true),
                      ),
                    ),
                ],
              ),
            )
          else if (_showTimer)
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: TournamentTimerBar(tournamentId: widget.gameId),
              ),
            ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final padding = EdgeInsets.fromLTRB(
                  portrait ? 8 : 16,
                  portrait ? 4 : 16,
                  portrait ? 8 : 16,
                  portrait ? 8 : 16,
                );
                return ListView(
                  padding: padding,
                  children: [
                    if (faceToFacePortrait)
                      SizedBox(
                        height: math.max(
                          0.0,
                          constraints.maxHeight - padding.vertical,
                        ),
                        child: _faceToFacePortraitLayout(),
                      )
                    else if (portrait) ...[
                      IntrinsicHeight(
                        child: Row(
                          children: [
                            Expanded(child: _playerCard(0)),
                            SizedBox(width: 56, child: _middleControls()),
                            const SizedBox(width: 12),
                            Expanded(child: _playerCard(1)),
                          ],
                        ),
                      ),
                      if (_showQuickActions) _quickActions(compact: true),
                    ] else ...[
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _playerCard(0)),
                            SizedBox(width: 56, child: _middleControls()),
                            Expanded(child: _playerCard(1)),
                          ],
                        ),
                      ),
                      if (_showQuickActions) _quickActions(compact: true),
                    ],
                    if (!faceToFacePortrait) ...[
                      const SizedBox(height: 8),
                      if (portrait && _showTools) _toolsSection(compact: true),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _faceToFacePortraitLayout() => CustomMultiChildLayout(
    key: const ValueKey('face-to-face-layout'),
    delegate: _FaceToFaceLayoutDelegate(),
    children: [
      LayoutId(
        id: _FaceToFaceLayoutSlot.playerTwo,
        child: RotatedBox(
          quarterTurns: 2,
          child: Column(
            key: const ValueKey('face-to-face-zone-player-1'),
            mainAxisSize: MainAxisSize.min,
            children: [
              _playerCard(1, compact: true),
              if (_showQuickActions)
                _quickActionsForPlayer(
                  1,
                  _playerColor(1),
                  compact: true,
                  showName: false,
                  includeFaceToFaceControls: true,
                ),
            ],
          ),
        ),
      ),
      LayoutId(
        id: _FaceToFaceLayoutSlot.controls,
        child: Column(
          key: const ValueKey('face-to-face-center-controls'),
          mainAxisSize: MainAxisSize.min,
          children: [
            _middleControls(horizontal: true, compact: true),
            if (_showQuickActions) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _quickMatchActions(compact: true),
                  const SizedBox(width: 8),
                  _quickModeButton(compact: true),
                ],
              ),
            ],
            if (_showTools) _toolsSection(compact: true),
          ],
        ),
      ),
      LayoutId(
        id: _FaceToFaceLayoutSlot.playerOne,
        child: Column(
          key: const ValueKey('face-to-face-zone-player-0'),
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_showQuickActions)
              _quickActionsForPlayer(
                0,
                _playerColor(0),
                compact: true,
                showName: false,
              ),
            _playerCard(0, compact: true),
          ],
        ),
      ),
    ],
  );

  Widget _playerCard(int index, {bool compact = false}) {
    final color = _playerColor(index);
    final portrait = MediaQuery.orientationOf(context) == Orientation.portrait;
    final faceToFacePortrait =
        portrait &&
        context.read<LifePointsSettingsProvider>().faceToFacePortrait;
    final lifePointFontSize = portrait
        ? (faceToFacePortrait ? 64.0 : null)
        : 68.0;
    return Card(
      key: ValueKey('life-points-player-$index'),
      margin: compact ? const EdgeInsets.symmetric(vertical: 2) : null,
      child: InkWell(
        onTap: () => _openCalculator(index),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: EdgeInsets.all(
            compact
                ? 4
                : portrait
                ? 8
                : 14,
          ),
          child: Column(
            children: [
              Text(
                _scoreLabel(index),
                style:
                    (compact
                            ? Theme.of(context).textTheme.titleSmall
                            : Theme.of(context).textTheme.titleLarge)
                        ?.copyWith(color: color, fontWeight: FontWeight.bold),
              ),
              if (_controller.roundResults.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final winner in _controller.roundResults)
                      _roundResultDot(index, winner, radius: compact ? 6 : 8),
                  ],
                ),
              ],
              SizedBox(
                height: compact
                    ? 2
                    : portrait
                    ? 4
                    : 8,
              ),
              InkWell(
                onTap: () => _editName(index),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        _controller.names[index],
                        overflow: TextOverflow.ellipsis,
                        style: compact
                            ? Theme.of(context).textTheme.titleSmall
                            : Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.edit, size: compact ? 14 : 16),
                  ],
                ),
              ),
              SizedBox(
                height: compact
                    ? 2
                    : portrait
                    ? 6
                    : 10,
              ),
              _RollingLifePoints(
                value: _controller.lifePoints[index],
                color: color,
                fontSize: lifePointFontSize,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _scoreLabel(int playerIndex) {
    var wins = 0;
    var draws = 0;
    var losses = 0;
    for (final winner in _controller.roundResults) {
      if (winner == null) {
        draws++;
      } else if (winner == playerIndex) {
        wins++;
      } else {
        losses++;
      }
    }
    return draws == 0 ? '$wins - $losses' : '$wins - $draws - $losses';
  }

  Widget _roundResultDot(
    int playerIndex,
    int? winnerIndex, {
    double radius = 8,
  }) {
    final color = winnerIndex == null
        ? Colors.grey
        : winnerIndex == playerIndex
        ? Colors.green
        : Colors.red;
    return Tooltip(
      message: winnerIndex == null
          ? 'Match nul'
          : winnerIndex == playerIndex
          ? 'Victoire'
          : 'Défaite',
      child: CircleAvatar(
        radius: radius,
        backgroundColor: color,
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Theme.of(context).colorScheme.onSurface,
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  Widget _quickActions({bool compact = false}) => _ActionSection(
    title: 'Calcul rapide',
    icon: Icons.flash_on,
    compact: compact,
    child: Column(
      children: [
        if (compact)
          Row(
            children: [
              const Expanded(child: SizedBox()),
              _quickModeButton(),
              const Expanded(child: SizedBox()),
            ],
          )
        else
          _quickModeButton(),
        if (compact)
          Row(
            children: [
              Expanded(
                child: Text(
                  _controller.names[0],
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _playerColor(0),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _controller.names[1],
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: _playerColor(1),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _quickActionsForPlayer(
                0,
                _playerColor(0),
                showName: !compact,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _quickActionsForPlayer(
                1,
                _playerColor(1),
                showName: !compact,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _quickMatchActions(),
      ],
    ),
  );

  Widget _quickMatchActions({bool compact = false}) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceAround,
    children: [
      _abandonButton(0, _playerColor(0), compact: compact),
      _drawButton(compact: compact),
      _abandonButton(1, _playerColor(1), compact: compact),
    ],
  );

  Widget _middleControls({bool horizontal = false, bool compact = false}) {
    final controls = [
      _middleActionButton(
        tooltip: 'Nouveau match : réinitialiser les résultats',
        icon: Icons.delete_sweep,
        color: Colors.deepOrange,
        onPressed: _confirmResetScore,
        compact: compact,
      ),
      _middleActionButton(
        tooltip: 'Annuler la dernière modification',
        icon: Icons.undo,
        color: Theme.of(context).colorScheme.primary,
        onPressed: _controller.history.isEmpty ? null : _controller.undo,
        compact: compact,
      ),
      _middleActionButton(
        tooltip: 'Nouvelle manche : réinitialiser les PV',
        icon: Icons.refresh,
        color: Colors.green.shade700,
        onPressed: _confirmReset,
        compact: compact,
      ),
    ];
    return Card(
      margin: EdgeInsets.zero,
      elevation: 4,
      clipBehavior: Clip.antiAlias,
      child: horizontal
          ? Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: controls,
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: controls,
            ),
    );
  }

  Widget _middleActionButton({
    required String tooltip,
    required IconData icon,
    required Color color,
    required VoidCallback? onPressed,
    bool compact = false,
  }) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      backgroundColor: color,
      foregroundColor: Colors.white,
      disabledBackgroundColor: Colors.grey.shade400,
      disabledForegroundColor: Colors.white70,
      elevation: 2,
      shadowColor: Colors.black38,
      minimumSize: compact ? const Size(36, 36) : null,
      padding: compact ? EdgeInsets.zero : null,
      visualDensity: compact ? VisualDensity.compact : null,
    ),
    icon: Icon(icon, size: 22),
  );

  Widget _toolsSection({bool compact = false}) => _ActionSection(
    title: 'Outils',
    icon: Icons.build,
    compact: compact,
    child: compact
        ? Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showRandom(true),
                  icon: const Icon(Icons.casino, size: 16),
                  label: const Text('Dé'),
                  style: _compactToolButtonStyle(),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showRandom(false),
                  icon: const Icon(Icons.toll, size: 16),
                  label: const Text('Pièce'),
                  style: _compactToolButtonStyle(),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _openHistory,
                  icon: const Icon(Icons.history, size: 16),
                  label: const Text('Historique'),
                  style: _compactToolButtonStyle(),
                ),
              ),
            ],
          )
        : Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => _showRandom(true),
                icon: const Icon(Icons.casino),
                label: const Text('Dé'),
              ),
              FilledButton.icon(
                onPressed: () => _showRandom(false),
                icon: const Icon(Icons.toll),
                label: const Text('Pièce'),
              ),
              OutlinedButton.icon(
                onPressed: _openHistory,
                icon: const Icon(Icons.history),
                label: const Text('Historique'),
              ),
            ],
          ),
  );

  ButtonStyle _compactToolButtonStyle() => OutlinedButton.styleFrom(
    padding: EdgeInsets.zero,
    visualDensity: VisualDensity.compact,
    textStyle: const TextStyle(fontSize: 12),
  );

  Widget _quickModeButton({bool compact = false}) => IconButton(
    tooltip: _quickAdditionMode
        ? 'Passer en soustraction'
        : 'Passer en addition',
    style: compact
        ? IconButton.styleFrom(
            minimumSize: const Size(36, 36),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
          )
        : null,
    icon: Text(
      _quickAdditionMode ? '-' : '+',
      style: TextStyle(
        color: _quickAdditionMode ? Colors.red : Colors.green,
        fontSize: 24,
        fontWeight: FontWeight.bold,
      ),
    ),
    onPressed: () => setState(() => _quickAdditionMode = !_quickAdditionMode),
  );

  Widget _visibilityButton({
    required IconData icon,
    required String tooltip,
    required bool visible,
    required VoidCallback onPressed,
  }) => IconButton(
    tooltip: tooltip,
    icon: Icon(icon, color: visible ? null : Colors.grey),
    onPressed: onPressed,
  );

  Widget _quickActionsForPlayer(
    int playerIndex,
    Color color, {
    bool compact = false,
    bool vertical = false,
    bool includeAbandon = false,
    bool includeFaceToFaceControls = false,
    bool showName = true,
  }) {
    const values = [50, 100, 200, 500, 1000];
    final buttons = [
      ...values.map(
        (value) => OutlinedButton(
          onPressed: () {
            final delta = _quickAdditionMode ? value : -value;
            _controller.change(
              playerIndex,
              delta,
              description: '${delta > 0 ? '+' : '-'}$value PV',
            );
          },
          style: OutlinedButton.styleFrom(
            foregroundColor: color,
            side: BorderSide(color: color),
            padding: compact
                ? EdgeInsets.zero
                : const EdgeInsets.symmetric(horizontal: 10),
            minimumSize: compact ? const Size(0, 34) : null,
            visualDensity: compact ? VisualDensity.compact : null,
            tapTargetSize: compact ? MaterialTapTargetSize.shrinkWrap : null,
          ),
          child: Text(
            '${_quickAdditionMode ? '+' : '-'}$value',
            style: compact ? const TextStyle(fontSize: 11) : null,
          ),
        ),
      ),
      OutlinedButton(
        onPressed: () => _quickAdditionMode
            ? _controller.multiplyByTwo(playerIndex)
            : _controller.divideByTwo(playerIndex),
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: color),
          padding: compact
              ? EdgeInsets.zero
              : const EdgeInsets.symmetric(horizontal: 10),
          minimumSize: compact ? const Size(0, 34) : null,
          visualDensity: compact ? VisualDensity.compact : null,
          tapTargetSize: compact ? MaterialTapTargetSize.shrinkWrap : null,
        ),
        child: Text(
          _quickAdditionMode ? 'x2' : '/2',
          style: compact ? const TextStyle(fontSize: 11) : null,
        ),
      ),
      if (includeFaceToFaceControls) ...[
        _abandonButton(playerIndex, color, compact: true),
        _quickModeButton(compact: true),
      ],
    ];
    final content = Column(
      key: ValueKey('quick-actions-player-$playerIndex'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showName) ...[
          Text(
            _controller.names[playerIndex],
            overflow: TextOverflow.ellipsis,
            textAlign: playerIndex == 1 ? TextAlign.right : TextAlign.left,
            style: TextStyle(color: color, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
        ],
        if (compact)
          Row(
            children: [
              for (final button in buttons)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1),
                    child: button,
                  ),
                ),
            ],
          )
        else if (vertical)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: buttons,
          )
        else
          Wrap(
            alignment: playerIndex == 1
                ? WrapAlignment.end
                : WrapAlignment.start,
            spacing: 6,
            runSpacing: 6,
            children: buttons,
          ),
      ],
    );
    if (!includeAbandon) return content;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        content,
        const SizedBox(height: 8),
        Center(child: _abandonButton(playerIndex, color)),
      ],
    );
  }

  Widget _abandonButton(int playerIndex, Color color, {bool compact = false}) =>
      IconButton(
        tooltip: 'Abandon ${_controller.names[playerIndex]}',
        color: color,
        style: compact
            ? IconButton.styleFrom(
                minimumSize: const Size(36, 36),
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
              )
            : null,
        onPressed: () => _confirmMatchEnd(
          playerIndex == 0
              ? _MatchEndType.abandonPlayer0
              : _MatchEndType.abandonPlayer1,
        ),
        icon: const Icon(Icons.flag),
      );

  Color _playerColor(int playerIndex) =>
      context.read<ThemeProvider>().playerColor(playerIndex);

  Widget _drawButton({bool compact = false}) => IconButton(
    tooltip: 'Match nul',
    color: Colors.grey,
    style: compact
        ? IconButton.styleFrom(
            minimumSize: const Size(36, 36),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
          )
        : null,
    onPressed: () => _confirmMatchEnd(_MatchEndType.draw),
    icon: const Icon(Icons.handshake),
  );
}

class _ActionSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool compact;
  final Widget child;

  const _ActionSection({
    required this.title,
    required this.icon,
    this.compact = false,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.only(bottom: compact ? 4 : 12),
    child: Padding(
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: 6, vertical: 4)
          : const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (!compact) Icon(icon, size: 20),
              if (!compact) ...[
                const SizedBox(width: 8),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
          if (!compact) const SizedBox(height: 8),
          child,
        ],
      ),
    ),
  );
}

class _RollingLifePoints extends StatefulWidget {
  final int value;
  final Color color;
  final double? fontSize;

  const _RollingLifePoints({
    required this.value,
    required this.color,
    this.fontSize,
  });

  @override
  State<_RollingLifePoints> createState() => _RollingLifePointsState();
}

class _RollingLifePointsState extends State<_RollingLifePoints>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;
  late Animation<double> _valueAnimation;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );
    _valueAnimation = AlwaysStoppedAnimation(widget.value.toDouble());
  }

  @override
  void didUpdateWidget(covariant _RollingLifePoints oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value) return;
    _valueAnimation = Tween<double>(
      begin: _valueAnimation.value,
      end: widget.value.toDouble(),
    ).animate(CurvedAnimation(parent: _animation, curve: Curves.easeOutCubic));
    _animation
      ..stop()
      ..reset()
      ..forward();
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _valueAnimation,
    builder: (_, _) => Text(
      _valueAnimation.value.round().toString(),
      style: Theme.of(context).textTheme.displaySmall?.copyWith(
        color: widget.color,
        fontSize: widget.fontSize,
        fontWeight: FontWeight.w900,
        fontFamily: 'monospace',
        letterSpacing: 1.5,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}

class _LifePointCalculator extends StatefulWidget {
  final LifePointsController controller;
  final int playerIndex;

  const _LifePointCalculator({
    required this.controller,
    required this.playerIndex,
  });

  @override
  State<_LifePointCalculator> createState() => _LifePointCalculatorState();
}

class _LifePointCalculatorState extends State<_LifePointCalculator> {
  String _input = '';
  final ValueNotifier<bool> _rotation = ValueNotifier(false);

  int get _value => int.tryParse(_input) ?? 0;

  @override
  void dispose() {
    _rotation.dispose();
    super.dispose();
  }

  void _append(String value) =>
      setState(() => _input = _input.isEmpty ? value : '$_input$value');

  void _multiplyInput(int factor) =>
      setState(() => _input = (_value * factor).toString());

  void _apply(int sign) {
    final amount = _value;
    if (amount != 0) {
      widget.controller.change(
        widget.playerIndex,
        sign * amount,
        description: '${sign > 0 ? '+' : '-'}$amount PV',
      );
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    return _rotatableDialog(
      _rotation,
      AlertDialog(
        title: Row(
          children: [
            Expanded(
              child: Text(
                'PV de ${widget.controller.names[widget.playerIndex]}',
              ),
            ),
            _dialogRotationButton(_rotation),
          ],
        ),
        content: landscape ? _landscapeContent() : _portraitContent(),
        actions: landscape ? null : _lifePointActions(),
      ),
    );
  }

  Widget _portraitContent() => SizedBox(
    width: 360,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _displayedValue(),
        _inputTools(),
        const SizedBox(height: 8),
        _numericPad(),
        const SizedBox(height: 8),
        _damageButton(),
      ],
    ),
  );

  Widget _landscapeContent() => SizedBox(
    width: 620,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _numericPad(compact: true)),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _displayedValue(),
              _inputTools(),
              const SizedBox(height: 8),
              _damageButton(),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _lifePointActions()[0]),
                  const SizedBox(width: 8),
                  Expanded(child: _lifePointActions()[1]),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _displayedValue() => Text(
    _input.isEmpty
        ? '${widget.controller.lifePoints[widget.playerIndex]}'
        : _input,
    style: Theme.of(context).textTheme.displaySmall,
  );

  Widget _inputTools() => Row(
    children: [
      Expanded(
        child: OutlinedButton(
          onPressed: () => setState(() => _input = ''),
          child: const Text('Effacer'),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: OutlinedButton(
          onPressed: () => setState(() {
            final value = _input.isEmpty
                ? widget.controller.lifePoints[widget.playerIndex]
                : _value;
            _input = (value ~/ 2).toString();
          }),
          child: const Text('/2'),
        ),
      ),
    ],
  );

  Widget _numericPad({bool compact = false}) => GridView.count(
    crossAxisCount: 3,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    mainAxisSpacing: 4,
    crossAxisSpacing: 4,
    childAspectRatio: compact ? 2.2 : 1.7,
    children: [
      for (final key in ['7', '8', '9', '4', '5', '6', '1', '2', '3'])
        _key(key, () => _append(key), compact: compact),
      _key('0', () => _append('0'), compact: compact),
      _key('00', () => _multiplyInput(100), compact: compact),
      _key('000', () => _multiplyInput(1000), compact: compact),
    ],
  );

  Widget _damageButton() => FilledButton.icon(
    onPressed: () async {
      final applied = await showDialog<bool>(
        context: context,
        builder: (_) => _DamageCalculator(
          controller: widget.controller,
          selectedDefender: widget.playerIndex,
          rotation: _rotation,
        ),
      );
      if (applied == true && mounted) {
        Navigator.pop(context);
      }
    },
    icon: const Icon(Icons.calculate),
    label: const Text('Calculer des dégâts'),
  );

  List<Widget> _lifePointActions() => [
    FilledButton(
      onPressed: () => _apply(-1),
      style: FilledButton.styleFrom(
        backgroundColor: Theme.of(context).colorScheme.error,
        foregroundColor: Theme.of(context).colorScheme.onError,
      ),
      child: const Text('Soustraire'),
    ),
    OutlinedButton(onPressed: () => _apply(1), child: const Text('Ajouter')),
  ];

  Widget _key(String label, VoidCallback action, {bool compact = false}) =>
      OutlinedButton(
        onPressed: action,
        style: compact
            ? OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4),
              )
            : null,
        child: Text(label, style: TextStyle(fontSize: compact ? 15 : 18)),
      );
}

class _DamageCalculator extends StatefulWidget {
  final LifePointsController controller;
  final int selectedDefender;
  final ValueNotifier<bool> rotation;

  const _DamageCalculator({
    required this.controller,
    required this.selectedDefender,
    required this.rotation,
  });

  @override
  State<_DamageCalculator> createState() => _DamageCalculatorState();
}

class _DamageCalculatorState extends State<_DamageCalculator> {
  int _attack = 0;
  int _defense = 0;

  Future<int?> _ask(String title) async {
    final input = TextEditingController();
    return showDialog<int>(
      context: context,
      builder: (ctx) => _rotatableDialog(
        widget.rotation,
        AlertDialog(
          title: Row(
            children: [
              Expanded(child: Text(title)),
              _dialogRotationButton(widget.rotation),
            ],
          ),
          content: TextField(
            controller: input,
            autofocus: true,
            keyboardType: TextInputType.number,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(ctx, int.tryParse(input.text) ?? 0),
              child: const Text('Valider'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changeAttack(int sign) async {
    final value = await _ask(
      sign > 0 ? 'Ajouter de l’attaque' : 'Enlever de l’attaque',
    );
    if (value != null) {
      setState(
        () => _attack = (_attack + sign * value).clamp(0, 999999).toInt(),
      );
    }
  }

  Future<void> _changeDefense(int sign) async {
    final value = await _ask(
      sign > 0 ? 'Ajouter à la défense' : 'Enlever de la défense',
    );
    if (value != null) {
      setState(
        () => _defense = (_defense + sign * value).clamp(0, 999999).toInt(),
      );
    }
  }

  void _apply() {
    final difference = _attack - _defense;
    final target = difference >= 0
        ? widget.selectedDefender
        : 1 - widget.selectedDefender;
    if (difference != 0) {
      widget.controller.change(
        target,
        -difference.abs(),
        description: 'Dégâts : attaque $_attack - défense $_defense',
      );
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => _rotatableDialog(
    widget.rotation,
    AlertDialog(
      title: Row(
        children: [
          const Expanded(child: Text('Calcul de dégâts')),
          _dialogRotationButton(widget.rotation),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _row('Attaque du monstre', _attack, _changeAttack),
          _row('Défense du défenseur', _defense, _changeDefense),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Retour'),
        ),
        FilledButton(onPressed: _apply, child: const Text('Soustraire les PV')),
      ],
    ),
  );

  Widget _row(String label, int value, Future<void> Function(int) action) =>
      Row(
        children: [
          Expanded(child: Text('$label : $value')),
          IconButton(
            onPressed: () => action(-1),
            icon: const Icon(Icons.remove),
          ),
          IconButton(onPressed: () => action(1), icon: const Icon(Icons.add)),
        ],
      );
}

class _RandomResultDialog extends StatefulWidget {
  final bool die;
  final Object result;
  final Color dieColor;

  const _RandomResultDialog({
    required this.die,
    required this.result,
    required this.dieColor,
  });

  @override
  State<_RandomResultDialog> createState() => _RandomResultDialogState();
}

class _RandomResultDialogState extends State<_RandomResultDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..forward();
  late int _dieResult;
  late bool _coinFront;
  late Color _dieColor;

  @override
  void initState() {
    super.initState();
    _dieResult = widget.result is int ? widget.result as int : 1;
    _coinFront = widget.result is bool && widget.result as bool;
    _dieColor = widget.dieColor;
  }

  void _reroll() {
    setState(() {
      _dieResult = math.Random().nextInt(6) + 1;
      _coinFront = math.Random().nextBool();
      _dieColor =
          Colors.primaries[math.Random().nextInt(Colors.primaries.length)];
    });
    _animation
      ..reset()
      ..forward();
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.die ? 'Dé lancé' : 'Pièce lancée'),
    content: AnimatedBuilder(
      animation: _animation,
      builder: (_, _) {
        final progress = _animation.value;
        if (widget.die) {
          return SizedBox(
            width: 180,
            height: 180,
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, .0015)
                ..rotateX(progress * math.pi * 8)
                ..rotateY(progress * math.pi * 11)
                ..rotateZ(progress * math.pi * 4),
              child: _Dice3D(
                value: progress > .82
                    ? _dieResult
                    : ((progress * 31).floor() % 6) + 1,
                color: _dieColor,
              ),
            ),
          );
        }
        final showFinal = progress > .9;
        return SizedBox(
          width: 180,
          height: 180,
          child: Transform.scale(
            scaleX: math.cos(progress * math.pi * 10).abs(),
            child: Image.asset(
              showFinal
                  ? (_coinFront
                        ? 'assets/life_points/coin_face_round.png'
                        : 'assets/life_points/coin_pile_round.png')
                  : (progress * 20).floor().isEven
                  ? 'assets/life_points/coin_face_round.png'
                  : 'assets/life_points/coin_pile_round.png',
              fit: BoxFit.contain,
            ),
          ),
        );
      },
    ),
    actions: [
      FilledButton.icon(
        onPressed: _reroll,
        icon: const Icon(Icons.refresh),
        label: const Text('Relancer'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Fermer'),
      ),
    ],
  );
}

class _Dice3D extends StatelessWidget {
  final int value;
  final Color color;

  const _Dice3D({required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    const depth = 48.0;
    Widget face(int number) => SizedBox(
      width: 96,
      height: 96,
      child: CustomPaint(painter: _DieFacePainter(number, color)),
    );
    Widget transformed(Widget child, Matrix4 matrix) =>
        Transform(alignment: Alignment.center, transform: matrix, child: child);
    return Stack(
      alignment: Alignment.center,
      children: [
        transformed(face(value), Matrix4.translationValues(0, 0, depth)),
        transformed(
          face((value % 6) + 1),
          Matrix4.translationValues(0, 0, -depth)..rotateY(math.pi),
        ),
        transformed(
          face(((value + 1) % 6) + 1),
          Matrix4.translationValues(depth, 0, 0)..rotateY(math.pi / 2),
        ),
        transformed(
          face(((value + 2) % 6) + 1),
          Matrix4.translationValues(-depth, 0, 0)..rotateY(-math.pi / 2),
        ),
        transformed(
          face(((value + 3) % 6) + 1),
          Matrix4.translationValues(0, -depth, 0)..rotateX(-math.pi / 2),
        ),
        transformed(
          face(((value + 4) % 6) + 1),
          Matrix4.translationValues(0, depth, 0)..rotateX(math.pi / 2),
        ),
      ],
    );
  }
}

class _DieFacePainter extends CustomPainter {
  final int value;
  final Color color;

  _DieFacePainter(this.value, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(16),
    );
    canvas.drawShadow(Path()..addRRect(rect), Colors.black54, 6, true);
    canvas.drawRRect(rect, Paint()..color = color);
    final points = [
      Offset(size.width * .25, size.height * .25),
      Offset(size.width * .5, size.height * .25),
      Offset(size.width * .75, size.height * .25),
      Offset(size.width * .25, size.height * .5),
      Offset(size.width * .5, size.height * .5),
      Offset(size.width * .75, size.height * .5),
      Offset(size.width * .25, size.height * .75),
      Offset(size.width * .5, size.height * .75),
      Offset(size.width * .75, size.height * .75),
    ];
    const layouts = <List<int>>[
      [4],
      [0, 8],
      [0, 4, 8],
      [0, 2, 6, 8],
      [0, 2, 4, 6, 8],
      [0, 2, 3, 5, 6, 8],
    ];
    final dot = Paint()..color = Colors.white;
    for (final index in layouts[value - 1]) {
      canvas.drawCircle(points[index], size.width * .07, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _DieFacePainter oldDelegate) =>
      oldDelegate.value != value || oldDelegate.color != color;
}
