import 'package:flutter/material.dart';

import '../services/tournament_timer_service.dart';

/// Barre de chronomètre optionnelle, réutilisable pour tous les formats de tournoi.
/// Paramétrable (durée par défaut 45 min), avec contrôles start/pause/reprise/stop/reset
/// et annonces vocales (TTS) à 5 minutes restantes et à l'expiration du temps.
///
/// L'état du chronomètre est délégué à [TournamentTimerRegistry] (persistant, indépendant
/// du cycle de vie de ce widget) : le décompte continue même si l'utilisateur quitte
/// l'écran du tournoi (autre onglet, autre écran) ou si l'application passe en arrière-plan.
class TournamentTimerBar extends StatefulWidget {
  final String tournamentId;
  const TournamentTimerBar({super.key, required this.tournamentId});

  @override
  State<TournamentTimerBar> createState() => _TournamentTimerBarState();
}

class _TournamentTimerBarState extends State<TournamentTimerBar> {
  late TournamentTimerController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TournamentTimerRegistry.forDisplay(widget.tournamentId);
    _controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant TournamentTimerBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tournamentId != widget.tournamentId) {
      _controller.removeListener(_onControllerChanged);
      _controller = TournamentTimerRegistry.forDisplay(widget.tournamentId);
      _controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _configureDuration() async {
    final textController = TextEditingController(
      text: _controller.configuredDuration.inMinutes.toString(),
    );
    final minutes = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Durée du timer'),
        content: TextField(
          controller: textController,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Durée en minutes'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(ctx, int.tryParse(textController.text.trim())),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
    if (minutes != null && minutes > 0) {
      _controller.configure(Duration(minutes: minutes));
    }
  }

  String _format(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final remaining = _controller.remaining;
    final isLowTime =
        remaining <= TournamentTimerController.lowTimeThreshold &&
        remaining > Duration.zero;
    final isFinished = _controller.state == TimerRunState.finished;
    final Color color = isFinished
        ? Colors.red
        : isLowTime
        ? Colors.orange
        : Theme.of(context).colorScheme.primary;

    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          children: [
            Icon(Icons.timer, color: color),
            const SizedBox(width: 8),
            Text(
              _format(remaining),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (isFinished) ...[
              const SizedBox(width: 8),
              Text(
                'Temps écoulé',
                style: TextStyle(color: color, fontWeight: FontWeight.bold),
              ),
            ],
            const Spacer(),
            if (_controller.state == TimerRunState.idle ||
                _controller.state == TimerRunState.finished)
              IconButton(
                tooltip: 'Démarrer',
                icon: const Icon(Icons.play_arrow),
                onPressed: _controller.start,
              ),
            if (_controller.state == TimerRunState.running)
              IconButton(
                tooltip: 'Mettre en pause',
                icon: const Icon(Icons.pause),
                onPressed: _controller.pause,
              ),
            if (_controller.state == TimerRunState.paused)
              IconButton(
                tooltip: 'Reprendre',
                icon: const Icon(Icons.play_arrow),
                onPressed: _controller.resume,
              ),
            IconButton(
              tooltip: 'Arrêter',
              icon: const Icon(Icons.stop),
              onPressed: _controller.state == TimerRunState.idle
                  ? null
                  : _controller.stop,
            ),
            IconButton(
              tooltip: 'Réinitialiser',
              icon: const Icon(Icons.refresh),
              onPressed: _controller.reset,
            ),
            IconButton(
              tooltip: 'Régler la durée',
              icon: const Icon(Icons.settings),
              onPressed: _configureDuration,
            ),
          ],
        ),
      ),
    );
  }
}
