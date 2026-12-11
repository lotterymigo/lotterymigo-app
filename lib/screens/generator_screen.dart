// Number Generator: quick-pick sets + "seen more often" (most-frequent)
// sets, matching the website's generator and printable Number Ideas spec.
// Random sets use a real RNG; frequent sets are computed from the loaded
// draw archive — never invented.

import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data_service.dart';
import '../models.dart';
import '../widgets.dart';

class GeneratorScreen extends StatefulWidget {
  const GeneratorScreen({super.key});

  @override
  State<GeneratorScreen> createState() => _GeneratorScreenState();
}

class _GeneratorScreenState extends State<GeneratorScreen> {
  Map<String, GameData>? _games;
  String _gameKey = 'POWERBALL';
  List<List<int>> _sets = [];
  String _mode = 'random'; // random | frequent

  @override
  void initState() {
    super.initState();
    DataService.loadDraws().then((r) {
      if (mounted) setState(() => _games = r.games);
    });
  }

  GameData get _game => _games![_gameKey]!;

  List<int> _randomSet(Random rng) {
    final whites = <int>{};
    while (whites.length < 5) {
      whites.add(rng.nextInt(_game.whiteMax) + 1);
    }
    final sorted = whites.toList()..sort();
    return [...sorted, rng.nextInt(_game.specialMax) + 1];
  }

  List<int> _frequentSet() {
    final wf = _game.whiteFrequency();
    final sf = _game.specialFrequency();
    final topWhites = wf.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final whites = topWhites.take(5).map((e) => e.key).toList()..sort();
    final topSpecial = sf.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [...whites, topSpecial.first.key];
  }

  void _generate() {
    final rng = Random();
    setState(() {
      _sets = List.generate(
        5,
        (_) => _mode == 'frequent' ? _frequentSet() : _randomSet(rng),
      );
    });
  }

  Future<void> _saveSet(List<int> set) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('favorite_sets');
    final list = raw == null
        ? <Map<String, dynamic>>[]
        : (jsonDecode(raw) as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
    list.add({'game': _gameKey, 'numbers': set});
    await prefs.setString('favorite_sets', jsonEncode(list));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saved to Favorites.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final games = _games;
    if (games == null) {
      return const Scaffold(
          body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Number Generator')),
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
                    onChanged: (v) => setState(() {
                      _gameKey = v!;
                      _sets = [];
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButton<String>(
                    value: _mode,
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(
                          value: 'random', child: Text('Quick pick')),
                      DropdownMenuItem(
                          value: 'frequent',
                          child: Text('Seen more often')),
                    ],
                    onChanged: (v) => setState(() {
                      _mode = v!;
                      _sets = [];
                    }),
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            onPressed: _generate,
            icon: const Icon(Icons.casino),
            label: const Text('Generate 5 sets'),
          ),
          if (_mode == 'frequent')
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                '"Seen more often" = the most frequently drawn balls in the '
                'loaded archive. It does not make a win more likely.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12),
              ),
            ),
          Expanded(
            child: ListView.builder(
              itemCount: _sets.length,
              itemBuilder: (context, i) {
                final set = _sets[i];
                return Card(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Text('Set ${i + 1}',
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(width: 12),
                        for (final n in set.sublist(0, 5)) ...[
                          Ball(n, size: 34),
                          const SizedBox(width: 4),
                        ],
                        const SizedBox(width: 6),
                        Ball(set[5], special: true, size: 34),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.favorite_border),
                          tooltip: 'Save to Favorites',
                          onPressed: () => _saveSet(set),
                        ),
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
