import 'package:flutter/material.dart';

import '../../services/elo_service.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final EloService _service = EloService();
  late Future<List<EloRanking>> _rankings;

  @override
  void initState() {
    super.initState();
    _rankings = _service.rankings();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard')),
      body: FutureBuilder<List<EloRanking>>(
        future: _rankings,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data!;
          if (data.isEmpty || data.every((r) => r.matches == 0)) {
            return const Center(child: Text('Aucun match terminé.'));
          }
          final mostMatches = _max(data, (r) => r.matches);
          final mostWins = _max(data, (r) => r.wins);
          final bestWinRate = _max(
            data.where((r) => r.matches > 0).toList(),
            (r) => r.winRate,
          );
          final bestGain = _max(data, (r) => r.eloGain);
          final bestStreak = _max(data, (r) => r.bestWinStreak);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _metric(
                'Plus de matchs joués',
                mostMatches,
                '${mostMatches.first.matches}',
              ),
              _metric('Plus de victoires', mostWins, '${mostWins.first.wins}'),
              _metric(
                'Meilleur winrate',
                bestWinRate,
                '${(bestWinRate.first.winRate * 100).toStringAsFixed(1)} %',
              ),
              _metric(
                'Meilleure évolution',
                bestGain,
                '${bestGain.first.eloGain >= 0 ? '+' : ''}${bestGain.first.eloGain} Elo',
              ),
              _metric(
                'Meilleure série de victoire',
                bestStreak,
                '${bestStreak.first.bestWinStreak}',
              ),
            ],
          );
        },
      ),
    );
  }

  List<EloRanking> _max(
    List<EloRanking> values,
    num Function(EloRanking) selector,
  ) {
    if (values.isEmpty) return const [];
    final best = values.map(selector).reduce((a, b) => a > b ? a : b);
    return values.where((r) => selector(r) == best).toList();
  }

  Widget _metric(String label, List<EloRanking> rankings, String value) {
    return _TiedMetricCard(label: label, rankings: rankings, value: value);
  }
}

class _TiedMetricCard extends StatefulWidget {
  final String label;
  final List<EloRanking> rankings;
  final String value;

  const _TiedMetricCard({
    required this.label,
    required this.rankings,
    required this.value,
  });

  @override
  State<_TiedMetricCard> createState() => _TiedMetricCardState();
}

class _TiedMetricCardState extends State<_TiedMetricCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final visible = _expanded
        ? widget.rankings
        : widget.rankings.take(2).toList();
    final hiddenCount = widget.rankings.length - visible.length;
    return Card(
      child: InkWell(
        onTap: widget.rankings.length > 2
            ? () => setState(() => _expanded = !_expanded)
            : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.label),
                    const SizedBox(height: 4),
                    Text(
                      visible.map((r) => r.pseudo).join(', ') +
                          (hiddenCount > 0 ? ', ...' : ''),
                      maxLines: _expanded ? null : 1,
                      overflow: _expanded
                          ? TextOverflow.visible
                          : TextOverflow.ellipsis,
                    ),
                    if (widget.rankings.length > 2)
                      Text(
                        _expanded
                            ? 'Masquer'
                            : 'Afficher les $hiddenCount autres',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                widget.value,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
