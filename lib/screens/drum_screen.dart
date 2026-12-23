// Drum: 3D-looking glass blower. CustomPainter sphere with radial
// shading, specular highlight, metal stand/chute, and 14 numbered balls
// with simple physics (gravity, air jets while spinning, wall + ball
// collisions, depth scaling). Selected balls eject one by one to the tray.

import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../data_service.dart';
import '../models.dart';
import '../widgets.dart';

class _PhysBall {
  Offset pos;
  Offset prevPos; // for render interpolation between physics steps
  Offset vel;
  final int number;
  final double depth; // 0 back .. 1 front
  final double phase; // smooth turbulence phase (no per-frame randomness)
  final Color tint;
  _PhysBall(this.pos, this.vel, this.number, this.depth, this.phase, this.tint)
      : prevPos = pos;
  double get radius => 15 + depth * 9;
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
  int _ejectFlash = -1;

  static const _tints = [
    Color(0xFFFFFFFF), Color(0xFFFFF3E0), Color(0xFFE3F2FD),
    Color(0xFFFCE4EC), Color(0xFFE8F5E9), Color(0xFFFFF8E1),
  ];

  GameData get _game => _games![_gameKey]!;

  void _seedBalls() {
    _balls.clear();
    // 14 balls: readable, not crowded. Include target whites when spinning
    // so ejected numbers are actually visible in the blower.
    final nums = <int>{..._target.take(5)};
    while (nums.length < 14) {
      nums.add(_rng.nextInt(_game.whiteMax) + 1);
    }
    var i = 0;
    for (final n in nums) {
      // Rejection-sample a spot that does not overlap existing balls,
      // so the first frames do not pop apart.
      Offset pos = Offset.zero;
      for (var attempt = 0; attempt < 60; attempt++) {
        final a = _rng.nextDouble() * 2 * pi;
        final r = sqrt(_rng.nextDouble()) * 0.68;
        pos = Offset(cos(a) * r, sin(a) * r * 0.8 + 0.12);
        if (_balls.every((b) => (b.pos - pos).distance > 0.24)) break;
      }
      _balls.add(_PhysBall(
        pos,
        Offset((_rng.nextDouble() - .5) * .3, (_rng.nextDouble() - .5) * .3),
        n, _rng.nextDouble(), _rng.nextDouble() * 2 * pi,
        _tints[i++ % _tints.length],
      ));
    }
    _balls.sort((a, b) => a.depth.compareTo(b.depth));
  }

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
    DataService.loadDraws().then((r) {
      if (mounted) {
        setState(() { _games = r.games; _seedBalls(); });
      }
    });
  }

  @override
  void dispose() { _ticker.dispose(); super.dispose(); }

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
      final idx = (_spinTime / 0.75).floor();
      if (idx > _revealed.length && _revealed.length < _target.length) {
        _revealed.add(_target[_revealed.length]);
        _ejectFlash = _revealed.last;
      }
      if (_revealed.length >= _target.length && _spinTime > 5.2) {
        _spinning = false; // _air eases down, balls settle smoothly
      }
    }
    for (final b in _balls) {
      b.prevPos = b.pos;
      var v = b.vel;
      // Gravity, reduced while air lifts the balls.
      v = Offset(v.dx, v.dy + (1.9 - 1.1 * _air) * dt);
      if (_air > 0.01) {
        // Smooth deterministic turbulence (sines), not random jitter.
        final sway = sin(_time * 2.1 + b.phase) +
            0.5 * sin(_time * 3.7 + b.phase * 1.7);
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
      final rr = 1 - b.radius / 160;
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
      for (var j = i + 1; j < _balls.length; j++) {
        final a = _balls[i], c = _balls[j];
        final delta = c.pos - a.pos;
        final minD = (a.radius + c.radius) / 160;
        final d = delta.distance;
        if (d > 0.0001 && d < minD) {
          final n = delta / d;
          final push = n * ((minD - d) * 0.4);
          a.pos -= push;
          c.pos += push;
          final rel = (c.vel - a.vel).dx * n.dx +
              (c.vel - a.vel).dy * n.dy;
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
      _seedBalls();
      for (final b in _balls) {
        b.vel = Offset((_rng.nextDouble() - .5) * 1.2,
            -0.5 - _rng.nextDouble() * 0.8);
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
      body: SingleChildScrollView(
        child: Column(children: [
          const DisclaimerBanner(),
          Padding(
            padding: const EdgeInsets.all(12),
            child: DropdownButton<String>(
              value: _gameKey, isExpanded: true,
              items: games.keys.map((k) => DropdownMenuItem(
                  value: k, child: Text(games[k]!.displayName))).toList(),
              onChanged: _spinning ? null : (v) => setState(() {
                _gameKey = v!; _revealed = []; _seedBalls();
              }),
            ),
          ),
          SizedBox(
            width: 340, height: 400,
            child: CustomPaint(
              painter: _DrumPainter(_balls, _air, _ejectFlash, _renderAlpha),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 6, alignment: WrapAlignment.center, children: [
            for (var i = 0; i < _revealed.length; i++)
              Ball(_revealed[i], special: i == 5, size: 44, gameKey: _gameKey),
            for (var i = _revealed.length; i < 6; i++)
              Container(width: 44, height: 44,
                decoration: BoxDecoration(shape: BoxShape.circle,
                    border: Border.all(color: Colors.grey.shade300))),
          ]),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            onPressed: _spinning ? null : _spin,
            icon: const Icon(Icons.air),
            label: Text(_spinning ? 'Blowing…' : 'Start the blower'),
          ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('A fun simulation only — drum results are random '
                'and have nothing to do with real draws.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
          ),
        ]),
      ),
    );
  }
}

class _DrumPainter extends CustomPainter {
  final List<_PhysBall> balls;
  final double air;
  final int ejectFlash;
  final double alpha; // interpolation between physics steps
  _DrumPainter(this.balls, this.air, this.ejectFlash, this.alpha);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, 175);
    const r = 160.0;
    // Floor shadow
    canvas.drawOval(
      Rect.fromCenter(center: Offset(center.dx, 382), width: 240, height: 26),
      Paint()..color = Colors.black.withValues(alpha: .22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    // Metal stand legs + base
    final metal = Paint()
      ..shader = const LinearGradient(colors: [
        Color(0xFF90A4AE), Color(0xFF455A64), Color(0xFF78909C)])
          .createShader(Rect.fromLTWH(0, 300, size.width, 90));
    for (final s in [-1.0, 1.0]) {
      final leg = Path()
        ..moveTo(center.dx + s * 55, 305)
        ..lineTo(center.dx + s * 105, 378)
        ..lineTo(center.dx + s * 82, 378)
        ..lineTo(center.dx + s * 38, 312)..close();
      canvas.drawPath(leg, metal);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(center.dx, 380), width: 250, height: 18),
          const Radius.circular(8)), metal);
    // Back interior of glass sphere
    canvas.drawCircle(center, r, Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.45), radius: 1.15,
        colors: const [Color(0xFF37474F), Color(0xFF16232B), Color(0xFF060B0F)],
      ).createShader(Rect.fromCircle(center: center, radius: r)));
    // Air jet streaks while blowing
    if (air > 0.02) {
      final jet = Paint()..color = Colors.white.withValues(alpha: .10 * air)
        ..strokeWidth = 5..strokeCap = StrokeCap.round;
      final rng = Random(DateTime.now().millisecondsSinceEpoch ~/ 90);
      for (var i = 0; i < 14; i++) {
        final x = center.dx + (rng.nextDouble() - .5) * 220;
        final y = center.dy + 90 - rng.nextDouble() * 170;
        canvas.drawLine(Offset(x, y + 34), Offset(x + (rng.nextDouble() - .5) * 24, y), jet);
      }
    }
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: center, radius: r)));
    for (final b in balls) {
      final p = center + Offset.lerp(b.prevPos, b.pos, alpha)! * r;
      final br = b.radius;
      // Drop shadow inside sphere
      canvas.drawCircle(p + const Offset(3, 5), br,
          Paint()..color = Colors.black.withValues(alpha: .35));
      // Shaded ball: bright top-left, dark rim bottom-right
      canvas.drawCircle(p, br, Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.45, -0.5), radius: 1.05,
          colors: [Colors.white, b.tint, const Color(0xFF9E9E9E)],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: p, radius: br)));
      if (b.number == ejectFlash && air > 0.05) {
        canvas.drawCircle(p, br + 3, Paint()
          ..color = Colors.amber..style = PaintingStyle.stroke..strokeWidth = 3);
      }
      // Specular dot
      canvas.drawCircle(p + Offset(-br * .38, -br * .42), br * .22,
          Paint()..color = Colors.white.withValues(alpha: .95));
      final tp = TextPainter(
        text: TextSpan(text: '${b.number}', style: TextStyle(
          color: Colors.black87, fontWeight: FontWeight.w800,
          fontSize: br * .82)),
        textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    }
    canvas.restore();
    // Glass front: sheen, highlight arc, rim
    canvas.drawCircle(center, r, Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.5, -0.6), radius: 1.2,
        colors: [Colors.white.withValues(alpha: .20),
                 Colors.transparent, Colors.black.withValues(alpha: .28)],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: r)));
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r - 14),
      pi * 0.95, pi * 0.55, false,
      Paint()..color = Colors.white.withValues(alpha: .55)
        ..style = PaintingStyle.stroke..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    canvas.drawCircle(center, r, Paint()
      ..color = const Color(0xFFB0BEC5)
      ..style = PaintingStyle.stroke..strokeWidth = 5);
    // Top chute / cap where balls eject
    final chute = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(center.dx, center.dy - r - 4),
            width: 74, height: 34), const Radius.circular(10));
    canvas.drawRRect(chute, metal);
    canvas.drawRRect(chute, Paint()..color = Colors.black38
      ..style = PaintingStyle.stroke..strokeWidth = 2);
    canvas.drawCircle(Offset(center.dx, center.dy - r - 4), 11,
        Paint()..color = air > 0.05 ? Colors.amber : const Color(0xFF263238));
  }

  @override
  bool shouldRepaint(covariant _DrumPainter old) => true;
}
