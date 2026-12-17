// Draw History: every loaded draw per game (date, numbers, multiplier).
// Reuses the data DataService already fetches — no extra network calls.

import 'package:material_ui/material_ui.dart';

import '../data_service.dart';
import '../models.dart';
import '../widgets.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  Map<String, GameData>? _games;
  String _gameKey = 'POWERBALL';
  bool _live = false;

  @override
  void initState() {
    super.initState();
    DataService.loadDraws().then((r) {
      if (mounted) {
        setState(() {
          _games = r.games;
          _live = r.live;
          if (!_games!.containsKey(_gameKey)) {
            _gameKey = _games!.keys.first;
          }
        });
      }
    });
  }

  void _showDraw(Draw draw, GameData game) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${game.displayName} — ${draw.date}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final n in draw.whites) Ball(n),
                Ball(draw.special, special: true, gameKey: game.key),
              ],
            ),
            const SizedBox(height: 12),
            Text(
                '${game.key == 'MEGAMILLIONS' ? 'Gold' : 'Red'} ${game.specialLabel}'),
            if (draw.multiplier != null)
              Text('Multiplier: x${draw.multiplier}'),
            const SizedBox(height: 8),
            const Text(
              'Stats only — this is a past draw, not a prediction. '
              'Use the Checker tab to test your numbers against loaded draws.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final games = _games;
    if (games == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final game = games[_gameKey]!;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Draw History'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              label: Text(_live ? 'Live data' : 'Offline sample'),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          const DisclaimerBanner(),
          Padding(
            padding: const EdgeInsets.all(12),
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${game.draws.length} draws loaded'
                '${game.drawCount > 0 ? ' (of ${game.drawCount} total)' : ''} — tap a draw for details.',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: ListView.builder(
              itemCount: game.draws.length,
              itemBuilder: (context, i) {
                final draw = game.draws[i];
                return InkWell(
                  onTap: () => _showDraw(draw, game),
                  child: DrawRow(
                    draw: draw,
                    specialLabel: game.specialLabel,
                    gameKey: game.key,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
