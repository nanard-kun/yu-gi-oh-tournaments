import 'dart:math';

import 'package:flutter/material.dart';
import '../../models/enums.dart';
import '../../services/elo_service.dart';
import '../tournaments/tournament_detail_screen.dart';

class EloScreen extends StatefulWidget {
  const EloScreen({super.key});

  @override
  State<EloScreen> createState() => _EloScreenState();
}

class _EloScreenState extends State<EloScreen> {
  final EloService _service = EloService();
  bool _seasonal = false;
  int? _season;
  Era? _era;
  List<int> _seasons = [];
  List<Era> _eras = [];
  Future<List<EloRanking>>? _rankings;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _seasons = await _service.seasons();
    _eras = await _service.eras();
    if (_season == null && _seasons.isNotEmpty) _season = _seasons.first;
    if (mounted) {
      setState(() {
        _rankings = _service.rankings(
          season: _seasonal ? _season : null,
          era: _era,
        );
      });
    }
  }

  void _refresh() {
    setState(() {
      _rankings = _service.rankings(
        season: _seasonal ? _season : null,
        era: _era,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Classement Elo')),
      body: FutureBuilder<List<EloRanking>>(
        future: _rankings,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final rankings = snapshot.data!;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('Global')),
                        ButtonSegment(value: true, label: Text('Saisonnier')),
                      ],
                      selected: {_seasonal},
                      onSelectionChanged: (v) {
                        setState(() {
                          _seasonal = v.first;
                          _refresh();
                        });
                      },
                    ),
                    if (_seasonal && _seasons.isNotEmpty)
                      DropdownButton<int>(
                        value: _season,
                        items: _seasons
                            .map(
                              (year) => DropdownMenuItem(
                                value: year,
                                child: Text('Classement $year'),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          _season = value;
                          _refresh();
                        },
                      ),
                    DropdownButton<Era?>(
                      value: _era,
                      hint: const Text('Tous les formats'),
                      items: [
                        const DropdownMenuItem<Era?>(
                          value: null,
                          child: Text('Tous les formats'),
                        ),
                        ..._eras.map(
                          (era) => DropdownMenuItem(
                            value: era,
                            child: Text(era.label),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        _era = value;
                        _refresh();
                      },
                    ),
                  ],
                ),
              ),
              Expanded(
                child: rankings.isEmpty
                    ? const Center(child: Text('Aucun match terminé.'))
                    : ListView.builder(
                        itemCount: rankings.length,
                        itemBuilder: (context, index) {
                          final ranking = rankings[index];
                          return ListTile(
                            leading: CircleAvatar(child: Text('${index + 1}')),
                            title: Text(
                              ranking.pseudo,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              '${ranking.matches} match${ranking.matches > 1 ? 's' : ''} • ${_percent(ranking.winRate)}',
                            ),
                            trailing: Text(
                              '${ranking.elo}',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    EloPlayerDetailScreen(ranking: ranking),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _percent(double value) => '${(value * 100).toStringAsFixed(1)} %';
}

class EloPlayerDetailScreen extends StatelessWidget {
  final EloRanking ranking;
  const EloPlayerDetailScreen({super.key, required this.ranking});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(ranking.pseudo)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            ranking.pseudo,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          Text(
            'Elo : ${ranking.elo}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            'Évolution : ${ranking.eloGain >= 0 ? '+' : ''}${ranking.eloGain} Elo',
          ),
          const SizedBox(height: 20),
          SizedBox(height: 290, child: _EloChart(points: ranking.history)),
          const SizedBox(height: 16),
          _stat(
            'Tournois joués',
            ranking.history
                .where((p) => p.tournamentNumber > 0)
                .map((p) => p.tournamentNumber)
                .toSet()
                .length
                .toString(),
          ),
          _stat('Matchs joués', ranking.matches.toString()),
          _stat('Victoires', ranking.wins.toString()),
          _stat('Défaites', ranking.losses.toString()),
          _stat('Winrate', '${(ranking.winRate * 100).toStringAsFixed(1)} %'),
          _stat('Série actuelle', '${ranking.currentWinStreak} victoire(s)'),
          _stat('Meilleure série', '${ranking.bestWinStreak} victoire(s)'),
        ],
      ),
    );
  }

  Widget _stat(String label, String value) => ListTile(
    dense: true,
    title: Text(label),
    trailing: Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
  );
}

class _EloChart extends StatefulWidget {
  final List<EloPoint> points;
  const _EloChart({required this.points});

  @override
  State<_EloChart> createState() => _EloChartState();
}

class _EloChartState extends State<_EloChart> {
  final TransformationController _controller = TransformationController();
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.points.isEmpty) {
      return const Center(child: Text('Pas encore de progression.'));
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final graphWidth = max(
          constraints.maxWidth - 52,
          widget.points.length * 58.0,
        );
        final minElo = widget.points
            .map((p) => p.elo)
            .reduce((a, b) => a < b ? a : b);
        final maxElo = widget.points
            .map((p) => p.elo)
            .reduce((a, b) => a > b ? a : b);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Axe fixe. Pincez pour zoomer, faites glisser pour parcourir.',
            ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 52,
                    child: CustomPaint(
                      painter: _EloAxisPainter(
                        minElo: minElo,
                        maxElo: maxElo,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTapUp: (details) {
                        final scale = _controller.value.getMaxScaleOnAxis();
                        final graphX =
                            (details.localPosition.dx +
                                _scrollController.offset) /
                            scale;
                        _showPoint(
                          context,
                          (graphX / graphWidth * widget.points.length)
                              .round()
                              .clamp(0, widget.points.length - 1),
                        );
                      },
                      child: SingleChildScrollView(
                        controller: _scrollController,
                        scrollDirection: Axis.horizontal,
                        child: InteractiveViewer(
                          transformationController: _controller,
                          minScale: 0.6,
                          maxScale: 5,
                          constrained: false,
                          boundaryMargin: const EdgeInsets.all(80),
                          child: SizedBox(
                            width: graphWidth,
                            height: 250,
                            child: CustomPaint(
                              painter: _EloChartPainter(
                                widget.points,
                                Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  void _showPoint(BuildContext context, int index) {
    final point = widget.points[index];
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(point.label.replaceAll('\n', ' — ')),
        content: Text('Elo : ${point.elo}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Fermer'),
          ),
          if (point.tournamentId != null && point.matchId != null)
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => TournamentDetailScreen(
                      tournamentId: point.tournamentId!,
                      focusMatchId: point.matchId!,
                    ),
                  ),
                );
              },
              child: const Text('Voir la manche'),
            ),
        ],
      ),
    );
  }
}

class _EloChartPainter extends CustomPainter {
  final List<EloPoint> points;
  final Color color;
  _EloChartPainter(this.points, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final minElo = points.map((p) => p.elo).reduce((a, b) => a < b ? a : b);
    final maxElo = points.map((p) => p.elo).reduce((a, b) => a > b ? a : b);
    final range = max(1, maxElo - minElo).toDouble();
    final chartLeft = 0.0;
    final chartBottom = size.height - 66;
    final chartWidth = size.width - chartLeft - 12;
    final chartHeight = chartBottom - 12;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    final gridPaint = Paint()
      ..color = color.withValues(alpha: 0.18)
      ..strokeWidth = 1;
    for (var i = 0; i <= 5; i++) {
      final y = 12 + chartHeight * i / 5;
      canvas.drawLine(
        Offset(chartLeft, y),
        Offset(size.width - 12, y),
        gridPaint,
      );
    }

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final x = points.length == 1
          ? chartLeft + chartWidth / 2
          : chartLeft + i * chartWidth / (points.length - 1);
      final y = chartBottom - (points[i].elo - minElo) / range * chartHeight;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 4, Paint()..color = color);
      final label = points[i].label.split('\n');
      _drawText(
        canvas,
        label.first,
        Offset(x - 40, chartBottom + 10),
        color,
        maxWidth: 80,
      );
      if (label.length > 1) {
        _drawText(
          canvas,
          label.last,
          Offset(x - 40, chartBottom + 28),
          color,
          maxWidth: 80,
        );
      }
    }
    canvas.drawPath(path, paint);
  }

  void _drawText(
    Canvas canvas,
    String value,
    Offset offset,
    Color color, {
    double maxWidth = 120,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(color: color, fontSize: 10),
      ),
      maxLines: 1,
      ellipsis: '…',
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _EloChartPainter oldDelegate) =>
      oldDelegate.points != points;
}

class _EloAxisPainter extends CustomPainter {
  final int minElo;
  final int maxElo;
  final Color color;

  _EloAxisPainter({
    required this.minElo,
    required this.maxElo,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final range = max(1, maxElo - minElo);
    final textPainter = TextPainter(textDirection: TextDirection.ltr);
    for (var i = 0; i <= 5; i++) {
      final y = 12 + (size.height - 78) * i / 5;
      textPainter.text = TextSpan(
        text: '${(maxElo - range * i / 5).round()}',
        style: TextStyle(color: color, fontSize: 10),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(0, y - 7));
    }
  }

  @override
  bool shouldRepaint(covariant _EloAxisPainter oldDelegate) =>
      oldDelegate.minElo != minElo ||
      oldDelegate.maxElo != maxElo ||
      oldDelegate.color != color;
}
