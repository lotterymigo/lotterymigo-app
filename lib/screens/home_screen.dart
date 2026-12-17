// Home: jackpot banner + countdown + latest draws for both games.

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data_service.dart';
import '../draw_schedule.dart';
import '../models.dart';
import '../notifications.dart';
import '../widgets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, GameData>? _games;
  Map<String, JackpotInfo>? _jackpots;
  bool _live = false;
  bool _remindersEnabled = false;
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
    NotificationService.isEnabled().then((v) {
      if (mounted) setState(() => _remindersEnabled = v);
    });
    _timer = Timer.periodic(
        const Duration(seconds: 1), (_) => setState(() => _now = DateTime.now()));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final draws = await DataService.loadDraws();
    final jackpots = await DataService.loadJackpots();
    if (!mounted) return;
    setState(() {
      _games = draws.games;
      _jackpots = jackpots.jackpots;
      _live = draws.live || jackpots.live;
    });
  }

  /// Next draw: real schedule — Powerball Mon/Wed/Sat ~10:59 PM ET,
  /// Mega Millions Tue/Fri ~11:00 PM ET (DST-aware, converted to local).
  /// Falls back to the jackpot feed's next draw date if the schedule
  /// cannot be computed.
  DateTime? _nextDrawTime(String key, String? dateStr) {
    try {
      return nextDrawLocal(key, _now);
    } catch (_) {
      if (dateStr == null || dateStr.isEmpty) return null;
      final parts = dateStr.split('-');
      if (parts.length != 3) return null;
      return DateTime(
        int.parse(parts[0]),
        int.parse(parts[1]),
        int.parse(parts[2]),
        23,
      );
    }
  }

  String _countdown(DateTime target) {
    final d = target.difference(_now);
    if (d.isNegative) return 'Draw time — check results soon';
    final days = d.inDays;
    final hours = d.inHours % 24;
    final mins = d.inMinutes % 60;
    final secs = d.inSeconds % 60;
    return '${days}d ${hours}h ${mins}m ${secs}s';
  }

  @override
  Widget build(BuildContext context) {
    final games = _games;
    if (games == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('LotteryMigo'),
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
          Expanded(
            child: ListView(
              children: [
                for (final key in ['POWERBALL', 'MEGAMILLIONS'])
                  if (games.containsKey(key))
                    _jackpotCard(key, games[key]!),
                Card(
                  margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: SwitchListTile(
                    title: const Text('Draw-night reminders'),
                    subtitle: const Text(
                      'A reminder 1 hour before each Powerball and Mega '
                      'Millions draw. Local only — no account, no server.',
                    ),
                    secondary: const Icon(Icons.notifications),
                    value: _remindersEnabled,
                    onChanged: (v) async {
                      await NotificationService.setEnabled(v);
                      if (mounted) setState(() => _remindersEnabled = v);
                    },
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text(
                    'Latest draws',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                for (final key in ['POWERBALL', 'MEGAMILLIONS'])
                  if (games.containsKey(key))
                    ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
                        child: Text(
                          games[key]!.displayName,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      for (final d in games[key]!.draws.take(5))
                        DrawRow(
                          draw: d,
                          specialLabel: games[key]!.specialLabel,
                          gameKey: key,
                        ),
                    ],
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'Data: NY Open Data (data.ny.gov) via lotterymigo.com. '
                    'Jackpot figures are estimates from the official sites.',
                    style:
                        TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _jackpotCard(String key, GameData game) {
    final jp = _jackpots?[key];
    final target = _nextDrawTime(key, jp?.nextDrawDate);
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      color: key == 'POWERBALL' ? Colors.red.shade50 : Colors.blue.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              game.displayName,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'Jackpot: ${jp?.jackpot ?? '—'}',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            Text('Cash value: ${jp?.cashValue ?? '—'}'),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.timer, size: 18),
                const SizedBox(width: 6),
                Text(
                  target == null
                      ? 'Next draw: ${jp?.nextDrawDate ?? '—'}'
                      : 'Next draw in ${_countdown(target)}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            if (jp != null)
              Text(
                'Next draw date: ${jp.nextDrawDate} · ${drawTimeLabel(key)}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
          ],
        ),
      ),
    );
  }
}
