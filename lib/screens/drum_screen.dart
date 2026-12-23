// Drum: game-show glass blower, matching the reference art — clear glass
// sphere on a gold vented base with a blue glow ring, dark stage with
// spotlights and confetti, and a clear tube rising from the sphere into a
// horizontal "WINNING NUMBERS" tube. 18 colorful numbered balls bounce
// with fixed-timestep physics; during a spin the six target balls eject
// one by one up the tube and land in the horizontal tube slots.

import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../data_service.dart';
import '../models.dart';
import '../widgets.dart';

/// Vivid ball colors, picked by number so a ball keeps its color in the
/// sphere, in the tube, and in its slot.
const _palette = [
  Color(0xFFE53935), // red
  Color(0xFF1E88E5), // blue
  Color(0xFF43A047), // green
  Color(0xFFFBC02D), // yellow
  Color(0xFF8E24AA), // purple
  Color(0xFFFB8C00), // orange
  Color(0xFFEC407A), // pink
  Color(0xFF00897B), // teal
  Color(0xFF3949AB), // indigo
  Color(0xFF7CB342), // lime
];

Color _colorFor(int number) => _palette[number % _palette.length];

/// Cubic ease-in-out for the eject trip up the tube.
double _easeInOut(double t) =>
    t < 0.5 ? 4 * t * t * t : 1 - 4 * (1 - t) * (1 - t) * (1 - t);

class _PhysBall {
  Offset pos;
  Offset prevPos; // for render interpolation between physics steps
  Offset vel;
  final int number;
  final double depth; // 0 back .. 1 front
  final double phase; // smooth turbulence phase (no per-frame randomness)

  /// 0..5 when this ball is one of the spin's target numbers, else -1.
  final int targetIndex;
  final bool special;

  /// True once the ball has left the sphere up the tube.
  bool ejected = false;

  _PhysBall(
    this.pos,
    this.vel,
    this.number,
    this.depth,
    this.phase, {
    this.targetIndex = -1,
    this.special = false,
  }) : prevPos = pos;

  double get radius => 13 + depth * 7; // px in the 360-wide design space
}

class DrumScreen extends StatefulWidget {
  const DrumScreen({super.key});
  @override
  State<DrumScreen> createState() => _DrumScreenState();
}

class _DrumScreenState extends State<DrumScreen>
    with SingleTickerProviderStateMixin {
  Map<String, GameData>? _games;
  String _gameKey = 'POWERBALL';
  List<int> _revealed = [];
  bool _spinning = false;
  final _rng = Random.secure();
  final List<_PhysBall> _balls = [];
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _accumulator = 0;
  double _renderAlpha = 1;
  double _time = 0;
  double _air = 0; // eased blower strength 0..1
  static const _fixedDt = 1 / 120; // fixed physics step: frame-rate independent
  double _spinTime = 0;
  List<int> _target = [];

  // Eject schedule: first ball leaves at 0.9s, then one every 0.95s,
  // each taking 0.85s to travel up the tube into its slot.
  static const _ejectFirst = 0.9;
  static const _ejectEvery = 0.95;
  static const _ejectDur = 0.85;
  int _ejectIndex = -1; // target index currently in the tube, -1 = none
  double _ejectProgress = 0; // 0..1 along the tube path

  static const _ballCount = 18; // colorful but readable, not crowded
  static const _sphereR = 138.0; // design-space sphere radius (px)

  GameData get _game => _games![_gameKey]!;

  void _seedBalls() {
    _balls.clear();
    // Target balls first (5 whites + special) so the numbers that eject
    // are visibly bouncing in the sphere; fillers are distinct whites.
    final entries = <({int n, int target, bool special})>[
      for (var i = 0; i < _target.length; i++)
        (n: _target[i], target: i, special: i == 5),
    ];
    final used = _target.toSet();
    while (entries.length < _ballCount) {
      final n = _rng.nextInt(_game.whiteMax) + 1;
      if (used.add(n)) entries.add((n: n, target: -1, special: false));
    }
    for (final e in entries) {
      // Rejection-sample a spot that does not overlap existing balls,
      // so the first frames do not pop apart.
      Offset pos = Offset.zero;
      for (var attempt = 0; attempt < 80; attempt++) {
        final a = _rng.nextDouble() * 2 * pi;
        final r = sqrt(_rng.nextDouble()) * 0.66;
        pos = Offset(cos(a) * r, sin(a) * r * 0.8 + 0.1);
        if (_balls.every((b) => (b.pos - pos).distance > 0.23)) break;
      }
      _balls.add(
        _PhysBall(
          pos,
          Offset((_rng.nextDouble() - .5) * .3, (_rng.nextDouble() - .5) * .3),
          e.n,
          _rng.nextDouble(),
          _rng.nextDouble() * 2 * pi,
          targetIndex: e.target,
          special: e.special,
        ),
      );
    }
    _balls.sort((a, b) => a.depth.compareTo(b.depth));
  }

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
    DataService.loadDraws().then((r) {
      if (mounted) {
        setState(() {
          _games = r.games;
          _seedBalls();
        });
      }
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    if (_games == null || _balls.isEmpty) return;
    var frameDt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (frameDt <= 0) return;
    // Clamp long frames (tab switch / hitch) instead of one huge step.
    if (frameDt > 1 / 30) frameDt = 1 / 30;
    _accumulator += frameDt;
    while (_accumulator >= _fixedDt) {
      _step(_fixedDt);
      _accumulator -= _fixedDt;
    }
    _renderAlpha = (_accumulator / _fixedDt).clamp(0.0, 1.0);
    if (mounted) setState(() {});
  }

  void _step(double dt) {
    // Normalized drum space: unit circle. Fixed dt => identical motion
    // at 60Hz, 90Hz and 120Hz displays.
    _time += dt;
    // Ease blower on/off (exponential smoothing, frame-rate independent).
    final targetAir = _spinning ? 1.0 : 0.0;
    _air += (targetAir - _air) * (1 - exp(-3.0 * dt));
    if (_spinning) {
      _spinTime += dt;
      // Land any eject whose tube trip has finished.
      while (_revealed.length < _target.length &&
          _spinTime >=
              _ejectFirst + _revealed.length * _ejectEvery + _ejectDur) {
        _revealed.add(_target[_revealed.length]);
      }
      // The next target ball is in the tube once its start time passes.
      final next = _revealed.length;
      if (next < _target.length &&
          _spinTime >= _ejectFirst + next * _ejectEvery) {
        _ejectIndex = next;
        _ejectProgress =
            ((_spinTime - _ejectFirst - next * _ejectEvery) / _ejectDur).clamp(
              0.0,
              1.0,
            );
        for (final b in _balls) {
          if (b.targetIndex == next) b.ejected = true;
        }
      } else {
        _ejectIndex = -1;
        _ejectProgress = 0;
      }
      if (_revealed.length >= _target.length &&
          _spinTime > _ejectFirst + 5 * _ejectEvery + _ejectDur + 0.5) {
        _spinning = false; // _air eases down, balls settle smoothly
        _ejectIndex = -1;
      }
    }
    for (final b in _balls) {
      if (b.ejected) continue;
      b.prevPos = b.pos;
      var v = b.vel;
      // Gravity, reduced while air lifts the balls.
      v = Offset(v.dx, v.dy + (1.9 - 1.1 * _air) * dt);
      if (_air > 0.01) {
        // Smooth deterministic turbulence (sines), not random jitter.
        final sway =
            sin(_time * 2.1 + b.phase) + 0.5 * sin(_time * 3.7 + b.phase * 1.7);
        final lift = 3.4 + 1.1 * sin(_time * 2.9 + b.phase * 2.3);
        // Stronger lift low in the drum, gentler near the top.
        final heightFactor = (0.75 - b.pos.dy).clamp(0.15, 1.4);
        v = Offset(
          v.dx + sway * 1.15 * _air * dt,
          v.dy - lift * heightFactor * _air * dt,
        );
      }
      // Frame-rate independent damping + soft speed cap.
      v = v * exp(-(_spinning ? 0.35 : 0.9) * dt);
      final speed = v.distance;
      const maxSpeed = 2.2;
      if (speed > maxSpeed) v = v * (maxSpeed / speed);
      var pos = b.pos + v * dt;
      final rr = 1 - b.radius / _sphereR;
      final d = pos.distance;
      if (d > rr && d > 0) {
        final n = pos / d;
        pos = n * rr;
        final dot = v.dx * n.dx + v.dy * n.dy;
        if (dot > 0) {
          // Reflect normal component with restitution, keep most
          // tangential motion so balls roll along the glass.
          final normal = n * dot;
          final tangent = v - normal;
          v = tangent * 0.94 - normal * 0.68;
        }
      }
      b.pos = pos;
      b.vel = v;
    }
    // Ball-ball: gentle positional correction + impulse only when
    // approaching (no velocity swapping, which caused jitter).
    for (var i = 0; i < _balls.length; i++) {
      if (_balls[i].ejected) continue;
      for (var j = i + 1; j < _balls.length; j++) {
        if (_balls[j].ejected) continue;
        final a = _balls[i], c = _balls[j];
        final delta = c.pos - a.pos;
        final minD = (a.radius + c.radius) / _sphereR;
        final d = delta.distance;
        if (d > 0.0001 && d < minD) {
          final n = delta / d;
          final push = n * ((minD - d) * 0.4);
          a.pos -= push;
          c.pos += push;
          final rel = (c.vel - a.vel).dx * n.dx + (c.vel - a.vel).dy * n.dy;
          if (rel < 0) {
            final impulse = n * (-rel * 0.72);
            a.vel -= impulse;
            c.vel += impulse;
          }
        }
      }
    }
  }

  void _spin() {
    if (_spinning) return;
    List<int> sorted;
    do {
      final pool = List<int>.generate(_game.whiteMax, (i) => i + 1)
        ..shuffle(_rng);
      sorted = pool.take(5).toList()..sort();
    } while (sorted.join(',') == _target.take(5).join(','));
    setState(() {
      _target = [...sorted, _rng.nextInt(_game.specialMax) + 1];
      _revealed = [];
      _spinning = true;
      _spinTime = 0;
      _ejectIndex = -1;
      _ejectProgress = 0;
      _seedBalls();
      for (final b in _balls) {
        b.vel = Offset(
          (_rng.nextDouble() - .5) * 1.2,
          -0.5 - _rng.nextDouble() * 0.8,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final games = _games;
    if (games == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Drum Draw')),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0B1026), Color(0xFF1B0F35), Color(0xFF070A18)],
          ),
        ),
        child: SingleChildScrollView(
          child: Column(
            children: [
              const DisclaimerBanner(),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: DropdownButton<String>(
                  value: _gameKey,
                  isExpanded: true,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                  dropdownColor: const Color(0xFF141B3D),
                  iconEnabledColor: const Color(0xFFF5B000),
                  underline: const SizedBox.shrink(),
                  items: games.keys
                      .map(
                        (k) => DropdownMenuItem(
                          value: k,
                          child: Text(games[k]!.displayName),
                        ),
                      )
                      .toList(),
                  onChanged: _spinning
                      ? null
                      : (v) => setState(() {
                          _gameKey = v!;
                          _target = [];
                          _revealed = [];
                          _ejectIndex = -1;
                          _seedBalls();
                        }),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: AspectRatio(
                  aspectRatio: 360 / 500,
                  child: CustomPaint(
                    painter: _DrumPainter(
                      balls: _balls,
                      air: _air,
                      alpha: _renderAlpha,
                      revealed: _revealed,
                      target: _target,
                      ejectIndex: _ejectIndex,
                      ejectProgress: _ejectProgress,
                      gameKey: _gameKey,
                      time: _time,
                      done: !_spinning && _revealed.length == 6,
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 26,
                child: _revealed.isEmpty
                    ? null
                    : Text(
                        'Your numbers: ${_revealed.join('  ')}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
              ElevatedButton.icon(
                onPressed: _spinning ? null : _spin,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF5B000),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 14,
                  ),
                ),
                icon: const Icon(Icons.air),
                label: Text(_spinning ? 'Blowing…' : 'Start the blower'),
              ),
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'A fun simulation only — drum results are random and have '
                  'nothing to do with real draws.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Paints the whole stage in a 360x500 design space, scaled to fit.
class _DrumPainter extends CustomPainter {
  final List<_PhysBall> balls;
  final double air;
  final double alpha; // interpolation between physics steps
  final List<int> revealed;
  final List<int> target;
  final int ejectIndex;
  final double ejectProgress;
  final String gameKey;
  final double time;
  final bool done;

  _DrumPainter({
    required this.balls,
    required this.air,
    required this.alpha,
    required this.revealed,
    required this.target,
    required this.ejectIndex,
    required this.ejectProgress,
    required this.gameKey,
    required this.time,
    required this.done,
  });

  // Design-space geometry.
  static const _cx = 180.0; // stage center x
  static const _tubeY = 54.0; // horizontal tube center y
  static const _sphereC = Offset(_cx, 305);
  static const _sphereR = 138.0;
  static double _slotX(int i) => 52 + i * 51.2; // 6 slots, left to right

  Color get _specialColor => gameKey == 'MEGAMILLIONS'
      ? const Color(0xFFF5B000) // gold Mega Ball
      : const Color(0xFFC62828); // red Powerball

  Paint _gold(Rect rect) => Paint()
    ..shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xFFFFE082),
        Color(0xFFD4A017),
        Color(0xFF8D6E00),
        Color(0xFFF9C846),
      ],
      stops: [0.0, 0.35, 0.75, 1.0],
    ).createShader(rect);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 360, size.height / 500);
    _paintStage(canvas);
    _paintVerticalTube(canvas);
    _paintSphere(canvas);
    _paintBase(canvas);
    _paintWinningTube(canvas);
    canvas.restore();
  }

  void _paintStage(Canvas canvas) {
    // Backdrop
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 360, 500),
        const Radius.circular(18),
      ),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF101736), Color(0xFF241047), Color(0xFF0A0D20)],
        ).createShader(const Rect.fromLTWH(0, 0, 360, 500)),
    );
    // Spotlight cones from the top corners and center.
    final spots = <(Offset, Color)>[
      (const Offset(38, 6), const Color(0xFFFFD54F)),
      (const Offset(180, 2), const Color(0xFF82B1FF)),
      (const Offset(322, 6), const Color(0xFFFF80AB)),
    ];
    for (final (src, color) in spots) {
      final cone = Path()
        ..moveTo(src.dx, src.dy)
        ..lineTo(src.dx - 95, 470)
        ..lineTo(src.dx + 95, 470)
        ..close();
      canvas.drawPath(cone, Paint()..color = color.withValues(alpha: 0.07));
      canvas.drawCircle(
        src,
        9,
        Paint()
          ..color = color.withValues(alpha: 0.85)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
      canvas.drawCircle(src, 4, Paint()..color = Colors.white);
    }
    // Side light strips.
    for (final x in [13.0, 347.0]) {
      for (var i = 0; i < 9; i++) {
        final y = 150.0 + i * 34;
        canvas.drawCircle(
          Offset(x, y),
          4.5,
          Paint()
            ..color = const Color(0xFFFFB74D).withValues(alpha: 0.8)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
        canvas.drawCircle(
          Offset(x, y),
          2.2,
          Paint()..color = const Color(0xFFFFE0B2),
        );
      }
    }
    // Confetti (fixed seed: same pieces every frame, gentle sway).
    final rng = Random(42);
    for (var i = 0; i < 80; i++) {
      final x = rng.nextDouble() * 360;
      final y = rng.nextDouble() * 480;
      final sway = sin(time * 0.9 + i * 1.7) * 2.5;
      canvas.save();
      canvas.translate(x + sway, y);
      canvas.rotate(rng.nextDouble() * pi);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: 6, height: 3),
        Paint()..color = _palette[i % _palette.length].withValues(alpha: 0.75),
      );
      canvas.restore();
    }
    // Floor glow under the machine.
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(_cx, 484), width: 330, height: 30),
      Paint()
        ..color = const Color(0xFF3949AB).withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
  }

  void _paintVerticalTube(Canvas canvas) {
    // Clear tube from the sphere collar up into the horizontal tube.
    final rect = Rect.fromLTRB(_cx - 18, _tubeY, _cx + 18, 176);
    canvas.drawRect(
      rect,
      Paint()..color = Colors.white.withValues(alpha: 0.07),
    );
    canvas.drawLine(
      Offset(_cx - 11, _tubeY + 6),
      Offset(_cx - 11, 168),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    for (final x in [_cx - 18, _cx + 18]) {
      canvas.drawLine(
        Offset(x, _tubeY),
        Offset(x, 176),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.45)
          ..strokeWidth = 2.5,
      );
    }
  }

  void _paintSphere(Canvas canvas) {
    // Back interior of the glass sphere.
    canvas.drawCircle(
      _sphereC,
      _sphereR,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 1.15,
          colors: const [
            Color(0xFF26355E),
            Color(0xFF141D3D),
            Color(0xFF080C1E),
          ],
        ).createShader(Rect.fromCircle(center: _sphereC, radius: _sphereR)),
    );
    // Air swirl streaks while blowing.
    if (air > 0.02) {
      final jet = Paint()
        ..color = Colors.white.withValues(alpha: 0.10 * air)
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 7; i++) {
        final phase = (time * 0.55 + i / 7) % 1.0;
        final x = _cx + sin(i * 2.4) * 78;
        final y = _sphereC.dy + 105 - phase * 205;
        canvas.drawLine(Offset(x, y + 32), Offset(x + 10, y), jet);
      }
    }
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: _sphereC, radius: _sphereR)),
    );
    for (final b in balls) {
      if (b.ejected) continue;
      final p = _sphereC + Offset.lerp(b.prevPos, b.pos, alpha)! * _sphereR;
      _drawBall(
        canvas,
        p,
        b.radius,
        b.number,
        b.special ? _specialColor : _colorFor(b.number),
      );
    }
    canvas.restore();
    // Glass front: sheen, highlight arc, rim.
    canvas.drawCircle(
      _sphereC,
      _sphereR,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.5, -0.6),
          radius: 1.2,
          colors: [
            Colors.white.withValues(alpha: 0.20),
            Colors.transparent,
            Colors.black.withValues(alpha: 0.26),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: _sphereC, radius: _sphereR)),
    );
    canvas.drawArc(
      Rect.fromCircle(center: _sphereC, radius: _sphereR - 15),
      pi * 0.95,
      pi * 0.55,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(
      _sphereC,
      _sphereR,
      Paint()
        ..color = const Color(0xFFCFD8E6).withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5,
    );
    // Gold collar where the tube meets the sphere.
    final collar = Rect.fromCenter(
      center: Offset(_cx, _sphereC.dy - _sphereR + 4),
      width: 96,
      height: 24,
    );
    canvas.drawOval(collar, _gold(collar));
    canvas.drawOval(
      collar,
      Paint()
        ..color = const Color(0xFF6D4C00)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(
        Offset(_cx - 36 + i * 18, collar.center.dy),
        2.6,
        Paint()..color = const Color(0xFF8D6E00),
      );
    }
  }

  void _paintBase(Canvas canvas) {
    // Gold truncated-cone body the sphere sits in.
    final body = Path()
      ..moveTo(92, 428)
      ..lineTo(268, 428)
      ..lineTo(294, 470)
      ..lineTo(66, 470)
      ..close();
    canvas.drawPath(body, _gold(const Rect.fromLTWH(66, 428, 228, 42)));
    canvas.drawPath(
      body,
      Paint()
        ..color = const Color(0xFF6D4C00)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    // Rim ellipse where sphere meets base.
    final rim = Rect.fromCenter(
      center: const Offset(_cx, 430),
      width: 196,
      height: 28,
    );
    canvas.drawOval(rim, _gold(rim));
    canvas.drawOval(
      rim,
      Paint()
        ..color = const Color(0xFF6D4C00)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    // Vent panels with slats.
    for (final left in [104.0, 198.0]) {
      final vent = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, 441, 58, 23),
        const Radius.circular(5),
      );
      canvas.drawRRect(vent, Paint()..color = const Color(0xFF14141C));
      for (var i = 0; i < 3; i++) {
        canvas.drawLine(
          Offset(left + 7, 447.5 + i * 6),
          Offset(left + 51, 447.5 + i * 6),
          Paint()
            ..color = const Color(0xFF5A6472)
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    // Platform with blue glow ring.
    final platform = Rect.fromCenter(
      center: const Offset(_cx, 476),
      width: 312,
      height: 34,
    );
    canvas.drawOval(platform, _gold(platform));
    canvas.drawOval(
      platform.inflate(2),
      Paint()
        ..color = const Color(0xFF40C4FF).withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawOval(
      platform,
      Paint()
        ..color = const Color(0xFFB3E5FC)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    for (var i = 0; i < 7; i++) {
      canvas.drawCircle(
        Offset(66 + i * 38, 480),
        2.6,
        Paint()..color = const Color(0xFF8D6E00),
      );
    }
  }

  void _paintWinningTube(Canvas canvas) {
    final tube = RRect.fromRectAndRadius(
      const Rect.fromLTRB(24, _tubeY - 22, 336, _tubeY + 22),
      const Radius.circular(22),
    );
    // Glow once all six numbers are in.
    if (done) {
      final pulse = 0.45 + 0.3 * sin(time * 4);
      canvas.drawRRect(
        tube.inflate(4),
        Paint()
          ..color = const Color(0xFFFFD54F).withValues(alpha: pulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
    }
    // Glass body.
    canvas.drawRRect(
      tube,
      Paint()..color = Colors.white.withValues(alpha: 0.10),
    );
    // Empty slot outlines.
    for (var i = revealed.length; i < 6; i++) {
      if (i == ejectIndex) continue;
      canvas.drawCircle(
        Offset(_slotX(i), _tubeY),
        19,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }
    // Landed winning balls.
    for (var i = 0; i < revealed.length; i++) {
      _drawBall(
        canvas,
        Offset(_slotX(i), _tubeY),
        19,
        revealed[i],
        i == 5 ? _specialColor : _colorFor(revealed[i]),
        ring: i == 5,
      );
    }
    // Ball currently travelling up the tube into its slot.
    if (ejectIndex >= 0 && ejectIndex < target.length) {
      final t = ejectProgress;
      final slot = Offset(_slotX(ejectIndex), _tubeY);
      final Offset pos;
      if (t < 0.55) {
        // Up the vertical tube from inside the sphere.
        final e = _easeInOut(t / 0.55);
        pos = Offset(_cx, 215 + (_tubeY - 215) * e);
      } else {
        // Along the horizontal tube to its slot.
        final e = _easeInOut((t - 0.55) / 0.45);
        pos = Offset(_cx + (slot.dx - _cx) * e, _tubeY);
      }
      _drawBall(
        canvas,
        pos,
        15 + 4 * t,
        target[ejectIndex],
        ejectIndex == 5 ? _specialColor : _colorFor(target[ejectIndex]),
        ring: ejectIndex == 5,
      );
    }
    // Tube sheen + outline over the balls, gold end bands and center ring.
    canvas.drawLine(
      const Offset(44, _tubeY - 13),
      const Offset(316, _tubeY - 13),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.4)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawRRect(
      tube,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    for (final x in [30.0, _cx, 330.0]) {
      final band = Rect.fromCenter(
        center: Offset(x, _tubeY),
        width: 10,
        height: 46,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(band, const Radius.circular(5)),
        _gold(band),
      );
    }
    // Hanging WINNING NUMBERS sign under the right of the tube.
    for (final x in [222.0, 318.0]) {
      canvas.drawLine(
        Offset(x, _tubeY + 22),
        Offset(x, _tubeY + 32),
        Paint()
          ..color = const Color(0xFFD4A017)
          ..strokeWidth = 3,
      );
    }
    final sign = RRect.fromRectAndRadius(
      const Rect.fromLTRB(204, _tubeY + 32, 336, _tubeY + 60),
      const Radius.circular(7),
    );
    canvas.drawRRect(sign, Paint()..color = const Color(0xFF0D1B4C));
    canvas.drawRRect(
      sign,
      Paint()
        ..color = const Color(0xFFF5B000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    final tp = TextPainter(
      text: const TextSpan(
        text: 'WINNING NUMBERS',
        style: TextStyle(
          color: Color(0xFFFFD54F),
          fontSize: 14.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(270 - tp.width / 2, _tubeY + 46 - tp.height / 2));
  }

  /// Colored glossy ball with a white number disc, like the reference.
  void _drawBall(
    Canvas canvas,
    Offset p,
    double r,
    int number,
    Color color, {
    bool ring = false,
  }) {
    canvas.drawCircle(
      p + const Offset(2.5, 4),
      r,
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );
    canvas.drawCircle(
      p,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.45, -0.5),
          radius: 1.05,
          colors: [
            Color.lerp(color, Colors.white, 0.55)!,
            color,
            Color.lerp(color, Colors.black, 0.45)!,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: p, radius: r)),
    );
    if (ring) {
      canvas.drawCircle(
        p,
        r + 1.5,
        Paint()
          ..color = const Color(0xFFF5B000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
    // White number disc.
    canvas.drawCircle(p, r * 0.58, Paint()..color = Colors.white);
    final tp = TextPainter(
      text: TextSpan(
        text: '$number',
        style: TextStyle(
          color: Colors.black87,
          fontWeight: FontWeight.w800,
          fontSize: r * 0.72,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    // Specular dot.
    canvas.drawCircle(
      p + Offset(-r * 0.42, -r * 0.48),
      r * 0.18,
      Paint()..color = Colors.white.withValues(alpha: 0.9),
    );
  }

  @override
  bool shouldRepaint(covariant _DrumPainter old) => true;
}
