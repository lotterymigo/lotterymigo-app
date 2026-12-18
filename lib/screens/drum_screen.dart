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
  int _phase = 0;

  /// 24 distinct balls filling the drum, idle and spinning, so it
  /// looks like a real lottery drum instead of an empty circle.
  List<int> _idleBalls() {
    final rng = Random();
    final balls = <int>{};
    while (balls.length < 24) {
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
    _phase = 0;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 90), (t) {
      ticks++;
      setState(() {
        _phase++;
        _shuffled = _idleBalls();
        // Reveal one ball every 8 ticks (~0.7s).
        if (ticks % 8 == 0 && _revealed.length < target.length) {
          _revealed.add(target[_revealed.length]);
        }
      });
      if (_revealed.length >= target.length) {
        t.cancel();
        setState(() => _spinning = false);
      }
    });
  }

  /// One ball inside the drum. Positions use a golden-angle spiral
  /// so 24 balls fill the sphere; while spinning each ball bounces
  /// on its own sine phase.
  Widget _drumBall(int index, int number) {
    const drumSize = 320.0;
    const ballSize = 40.0;
    final angle = index * 2.39996; // golden angle, radians
    final radius = 118 * sqrt((index + 0.5) / 24);
    final bounce = _spinning ? sin(_phase * 0.9 + index * 1.7) * 10 : 0.0;
    final sway = _spinning ? cos(_phase * 0.7 + index * 2.3) * 8 : 0.0;
    final x = drumSize / 2 + radius * cos(angle) + sway - ballSize / 2;
    final y = drumSize / 2 + radius * sin(angle) + bounce - ballSize / 2;
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 90),
      left: x,
      top: y,
      child: Ball(number, size: ballSize),
    );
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
          // Glass drum: sphere with rim, highlight, stand, and 24
          // numbered balls that bounce/shuffle while spinning.
          SizedBox(
            width: 320,
            height: 356,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                Container(
                  width: 320,
                  height: 320,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      center: const Alignment(-0.35, -0.4),
                      radius: 1.05,
                      colors: [
                        Colors.white,
                        Colors.indigo.shade50,
                        Colors.indigo.shade100,
                      ],
                    ),
                    border:
                        Border.all(color: Colors.indigo.shade300, width: 6),
                    boxShadow: const [
                      BoxShadow(
                          color: Colors.black26,
                          blurRadius: 12,
                          offset: Offset(0, 6)),
                    ],
                  ),
                  child: Stack(
                    children: [
                      for (var i = 0; i < _shuffled.length; i++)
                        _drumBall(i, _shuffled[i]),
                      // Glass highlight
                      Positioned(
                        left: 52,
                        top: 34,
                        child: Transform.rotate(
                          angle: -0.6,
                          child: Container(
                            width: 110,
                            height: 34,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Stand
                Positioned(
                  bottom: 18,
                  child: Container(
                    width: 90,
                    height: 26,
                    decoration: BoxDecoration(
                      color: Colors.indigo.shade400,
                      borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(6)),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  child: Container(
                    width: 180,
                    height: 18,
                    decoration: BoxDecoration(
                      color: Colors.indigo.shade600,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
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
