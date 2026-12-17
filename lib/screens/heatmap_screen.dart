// Heatmap & Charts: per-number frequency heatmap + top/least-drawn lists,
// computed from the loaded draw archive.

import 'package:material_ui/material_ui.dart';

import '../data_service.dart';
import '../models.dart';
import '../widgets.dart';

class HeatmapScreen extends StatefulWidget {
  const HeatmapScreen({super.key});

  @override
  State<HeatmapScreen> createState() => _HeatmapScreenState();
}

class _HeatmapScreenState extends State<HeatmapScreen> {
  Map<String, GameData>? _games;
  String _gameKey = 'POWERBALL';
  bool _showSpecial = false;

  @override
  void initState() {
    super.initState();
    DataService.loadDraws().then((r) {
      if (mounted) setState(() => _games = r.games);
    });
  }

  GameData get _game => _games![_gameKey]!;

  @override
  Widget build(BuildContext context) {
    final games = _games;
    if (games == null) {
      return const Scaffold(
          body: Center(child: CircularProgressIndicator()));
    }
    final freq = _showSpecial
        ? _game.specialFrequency()
        : _game.whiteFrequency();
    final maxN = _showSpecial ? _game.specialMax : _game.whiteMax;
    final maxFreq =
        freq.values.isEmpty ? 1 : freq.values.reduce((a, b) => a > b ? a : b);
    final sorted = freq.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      appBar: AppBar(title: const Text('Heatmap & Charts')),
      body: Column(
        children: [
          const DisclaimerBanner(),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButton<String>(
                    value: _gameKey,
                    isExpanded: true,
                    items: games.keys
                        .map((k) => DropdownMenuItem(
                            value: k, child: Text(games[k]!.displayName)))
                        .toList(),
                    onChanged: (v) => setState(() => _gameKey = v!),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButton<bool>(
                    value: _showSpecial,
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(
                          value: false, child: Text('White balls')),
                      DropdownMenuItem(
                          value: true, child: Text('Special ball')),
                    ],
                    onChanged: (v) => setState(() => _showSpecial = v!),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Frequency across ${_game.draws.length} loaded draws '
              '(${_game.drawCount} total in archive). Hotter = drawn more often. '
              'Orange = most frequent, blue = longest wait.',
              style: const TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        mainAxisSpacing: 4,
                        crossAxisSpacing: 4,
                      ),
                      itemCount: maxN,
                      itemBuilder: (context, i) {
                        final n = i + 1;
                        final count = freq[n] ?? 0;
                        final heat = maxFreq == 0 ? 0.0 : count / maxFreq;
                        return Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Color.lerp(Colors.blue.shade50,
                                Colors.red.shade600, heat),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '$n\n$count',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: heat > 0.6
                                  ? Colors.white
                                  : Colors.black87,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  _topList(
                    'Most frequent (hot)',
                    sorted.take(5).toList(),
                    ballColor: Colors.deepOrange.shade700,
                    ballBorder: Colors.deepOrange.shade900,
                  ),
                  _topList(
                    'Longest wait (least drawn)',
                    sorted.reversed.take(5).toList(),
                    ballColor: Colors.blue.shade700,
                    ballBorder: Colors.blue.shade900,
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _topList(String title, List<MapEntry<int, int>> entries,
      {required Color ballColor, required Color ballBorder}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ballColor,
                  border: Border.all(color: ballBorder, width: 1.5),
                ),
              ),
              const SizedBox(width: 8),
              Text(title,
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: ballColor)),
            ],
          ),
          const SizedBox(height: 4),
          for (final e in entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Ball(e.key,
                      size: 30, color: ballColor, borderColor: ballBorder),
                  const SizedBox(width: 8),
                  Text('${e.value} times'),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
