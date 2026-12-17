// Ticket Checker: enter your 5 white balls + special ball and see, for
// every loaded draw, how many balls matched (5+special, 5, 4+special, …).
// Pure stats — it never claims a prize, because prizes depend on the
// official rules and the exact draw.

import 'package:material_ui/material_ui.dart';

import '../data_service.dart';
import '../models.dart';
import '../widgets.dart';
import 'scanner_screen.dart';

class CheckerScreen extends StatefulWidget {
  /// Numbers pre-filled by the ticket scanner (5 whites + special).
  final List<int>? initialNumbers;

  const CheckerScreen({super.key, this.initialNumbers});

  @override
  State<CheckerScreen> createState() => _CheckerScreenState();
}

class _CheckerScreenState extends State<CheckerScreen> {
  Map<String, GameData>? _games;
  String _gameKey = 'POWERBALL';
  final _controllers =
      List.generate(6, (_) => TextEditingController());
  List<({Draw draw, int whiteHits, bool specialHit})> _results = [];
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialNumbers != null &&
        widget.initialNumbers!.length == 6) {
      for (var i = 0; i < 6; i++) {
        _controllers[i].text = '${widget.initialNumbers![i]}';
      }
    }
    DataService.loadDraws().then((r) {
      if (mounted) setState(() => _games = r.games);
    });
  }

  Future<void> _scanTicket() async {
    if (_games == null) return;
    final numbers = await Navigator.of(context).push<List<int>>(
      MaterialPageRoute(
        builder: (_) => ScannerScreen(game: _game),
      ),
    );
    if (numbers == null || numbers.length != 6 || !mounted) return;
    setState(() {
      for (var i = 0; i < 6; i++) {
        _controllers[i].text = '${numbers[i]}';
      }
      _results = [];
      _checked = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Scanned numbers filled in — check them, then tap Check.'),
      ),
    );
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  GameData get _game => _games![_gameKey]!;

  void _check() {
    final nums = _controllers.map((c) => int.tryParse(c.text)).toList();
    if (nums.any((n) => n == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter all 6 numbers.')),
      );
      return;
    }
    final whites = nums.sublist(0, 5).map((n) => n!).toSet();
    final special = nums[5]!;
    if (whites.length != 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('White balls must be 5 different numbers.')),
      );
      return;
    }
    if (whites.any((n) => n < 1 || n > _game.whiteMax) ||
        special < 1 ||
        special > _game.specialMax) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'Out of range: whites 1–${_game.whiteMax}, '
                '${_game.specialLabel} 1–${_game.specialMax}.')),
      );
      return;
    }
    final results = <({Draw draw, int whiteHits, bool specialHit})>[];
    for (final d in _game.draws) {
      final hits = d.whites.where(whites.contains).length;
      if (hits >= 3 || (hits == 2 && d.special == special)) {
        results.add((
          draw: d,
          whiteHits: hits,
          specialHit: d.special == special,
        ));
      }
    }
    setState(() {
      _results = results;
      _checked = true;
    });
  }

  String _matchLabel(int whiteHits, bool specialHit) {
    if (whiteHits == 5 && specialHit) return 'JACKPOT MATCH (5 + special)';
    if (whiteHits == 5) return '5 matched';
    if (whiteHits == 4 && specialHit) return '4 + special';
    if (whiteHits == 4) return '4 matched';
    if (whiteHits == 3 && specialHit) return '3 + special';
    if (whiteHits == 3) return '3 matched';
    if (whiteHits == 2 && specialHit) return '2 + special';
    return '$whiteHits matched';
  }

  @override
  Widget build(BuildContext context) {
    final games = _games;
    if (games == null) {
      return const Scaffold(
          body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Ticket Checker')),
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
                _results = [];
                _checked = false;
              }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                for (var i = 0; i < 6; i++) ...[
                  Expanded(
                    child: TextField(
                      controller: _controllers[i],
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        labelText: i == 5 ? _game.specialLabel : 'Ball ${i + 1}',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  if (i < 5) const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton.icon(
                onPressed: _check,
                icon: const Icon(Icons.search),
                label: const Text('Check against loaded draws'),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: _scanTicket,
                icon: const Icon(Icons.camera_alt),
                label: const Text('Scan ticket'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_checked)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                _results.isEmpty
                    ? 'No matches of 3+ balls in the ${_game.draws.length} loaded draws.'
                    : '${_results.length} draw(s) with 3+ balls matched '
                        '(out of ${_game.draws.length} loaded draws). '
                        'This is a stats check only — it is not a prize claim.',
                textAlign: TextAlign.center,
              ),
            ),
          Expanded(
            child: ListView.builder(
              itemCount: _results.length,
              itemBuilder: (context, i) {
                final r = _results[i];
                return Card(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: ListTile(
                    title: Text(
                      '${r.draw.date} — ${_matchLabel(r.whiteHits, r.specialHit)}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Wrap(
                      spacing: 4,
                      children: [
                        for (final n in r.draw.whites) Ball(n, size: 28),
                        Ball(r.draw.special,
                            special: true, size: 28, gameKey: _gameKey),
                      ],
                    ),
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
