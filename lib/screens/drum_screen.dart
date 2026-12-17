// Drum: animated draw simulation (like the website's physics drum, but a
// simple animated reveal here — no fake physics claims). Balls shuffle on
// screen, then settle one by one into the winning set.

import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data_service.dart';
import '../models.dart';
import '../widgets.dart';

class DrumScreen extends StatefulWidget {
  const DrumScreen({super.key});

  @override
  State<DrumScreen> createState() => _DrumScreenState();
}

class _DrumScreenState extends State<DrumScreen> {
  Map<String, GameData>? _games;
  String _gameKey = 'POWERBALL';
  List<int> _revealed = [];
  List<int> _shuffled = [];
  bool _spinning = false;
  Timer? _timer;

  /// Six distinct balls shown inside the drum while it is idle, so the
  /// drum is never blank before the first spin.
  List<int> _idleBalls() {
    final rng = Random();
    final balls = <int>{};
    while (balls.length < 6) {
      balls.add(rng.nextInt(_game.whiteMax) + 1);
    }
    return balls.toList();
  }

  @override
  void initState() {
    super.initState();
    DataService.loadDraws().then((r) {
      if (mounted) {
        setState(() {
          _games = r.games;
          _shuffled = _idleBalls();
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  GameData get _game => _games![_gameKey]!;

  void _spin() {
    if (_spinning) return;
    final rng = Random();
    final whites = <int>{};
    while (whites.length < 5) {
      whites.add(rng.nextInt(_game.whiteMax) + 1);
    }
    final sorted = whites.toList()..sort();
    final target = [...sorted, rng.nextInt(_game.specialMax) + 1];
    setState(() {
      _spinning = true;
      _revealed = [];
      _shuffled = _idleBalls();
    });
    var ticks = 0;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 120), (t) {
      ticks++;
      setState(() {
        _shuffled = _idleBalls();
        // Reveal one ball every 6 ticks (~0.7s).
        if (ticks % 6 == 0 && _revealed.length < target.length) {
          _revealed.add(target[_revealed.length]);
        }
      });
      if (_revealed.length >= target.length) {
        t.cancel();
        setState(() => _spinning = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final games = _games;
    if (games == null) {
      return const Scaffold(
          body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Drum Draw')),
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
              onChanged: (v) => setState(() {
                _gameKey = v!;
                _revealed = [];
                _shuffled = _idleBalls();
              }),
            ),
          ),
          const SizedBox(height: 8),
          // Drum: a ring of shuffling balls.
          Container(
            width: 280,
            height: 280,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.indigo.shade50,
              border: Border.all(color: Colors.indigo.shade200, width: 4),
            ),
            child: Center(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final n in _shuffled) Ball(n, size: 44),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < _revealed.length; i++)
                Ball(_revealed[i],
                    special: i == 5, size: 42, gameKey: _gameKey),
              for (var i = _revealed.length; i < 6; i++)
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _spinning ? null : _spin,
            icon: const Icon(Icons.play_arrow),
            label: Text(_spinning ? 'Drawing…' : 'Spin the drum'),
          ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'A fun simulation only — drum results are random and have '
              'nothing to do with real draws.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
