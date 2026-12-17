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

  /// Weighted pick of [count] distinct numbers from the most frequent
  /// [poolSize] entries, weighted by how often each was drawn. Sampling
  /// (instead of always taking the top 5) means each generated set is
  /// different — the old version returned the identical set 5 times.
  List<int> _weightedPick(
      Map<int, int> freq, int poolSize, int count, Random rng) {
    final pool = freq.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final candidates = pool.take(poolSize).toList();
    final picked = <int>[];
    while (picked.length < count && candidates.isNotEmpty) {
      final totalWeight =
          candidates.fold<int>(0, (sum, e) => sum + e.value);
      var roll = rng.nextInt(totalWeight);
      var index = 0;
      while (roll >= candidates[index].value) {
        roll -= candidates[index].value;
        index++;
      }
      picked.add(candidates.removeAt(index).key);
    }
    return picked;
  }

  List<int> _frequentSet(Random rng) {
    final wf = _game.whiteFrequency();
    final sf = _game.specialFrequency();
    if (wf.length < 5 || sf.isEmpty) return _randomSet(rng);
    final whites = _weightedPick(wf, 15, 5, rng)..sort();
    final special = _weightedPick(sf, 5, 1, rng).first;
    return [...whites, special];
  }

  void _generate() {
    final rng = Random();
    final sets = <List<int>>[];
    final seen = <String>{};
    var attempts = 0;
    // Always produce 5 distinct sets, whichever mode is selected.
    while (sets.length < 5 && attempts < 100) {
      attempts++;
      final set =
          _mode == 'frequent' ? _frequentSet(rng) : _randomSet(rng);
      if (seen.add(set.join(','))) sets.add(set);
    }
    setState(() => _sets = sets);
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
                        Ball(set[5],
                            special: true, size: 34, gameKey: _gameKey),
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
