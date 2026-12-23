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
  String _mode = 'random'; // random | frequent | longest | mix | balanced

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
  List<int> _weightedPick(Map<int, int> freq, int poolSize, int count,
      Random rng,
      {bool leastFirst = false, Set<int> exclude = const {}}) {
    final pool = freq.entries.where((e) => !exclude.contains(e.key)).toList()
      ..sort((a, b) => leastFirst
          ? a.value.compareTo(b.value)
          : b.value.compareTo(a.value));
    final candidates = pool.take(poolSize).toList();
    // Weight: frequent mode weights by count; longest-wait weights by
    // inverse count so the least-drawn are favoured but sets still vary.
    final maxCount = candidates.isEmpty
        ? 1
        : candidates.map((e) => e.value).reduce((a, b) => a > b ? a : b);
    int weightOf(MapEntry<int, int> e) =>
        (sqrt(leastFirst ? (maxCount - e.value + 1) : e.value) * 10).ceil();
    final picked = <int>[];
    while (picked.length < count && candidates.isNotEmpty) {
      final totalWeight =
          candidates.fold<int>(0, (sum, e) => sum + weightOf(e));
      var roll = rng.nextInt(totalWeight);
      var index = 0;
      while (roll >= weightOf(candidates[index])) {
        roll -= weightOf(candidates[index]);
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
    final whites = _weightedPick(wf, 25, 5, rng)..sort();
    final special = _weightedPick(sf, 10, 1, rng).first;
    return [...whites, special];
  }

  List<int> _longestSet(Random rng) {
    final wf = _game.whiteFrequency();
    final sf = _game.specialFrequency();
    if (wf.length < 5 || sf.isEmpty) return _randomSet(rng);
    final whites =
        _weightedPick(wf, 25, 5, rng, leastFirst: true)..sort();
    final special = _weightedPick(sf, 10, 1, rng, leastFirst: true).first;
    return [...whites, special];
  }

  /// 3 hot (most frequent) + 2 cold (longest wait) whites.
  List<int> _mixSet(Random rng) {
    final wf = _game.whiteFrequency();
    final sf = _game.specialFrequency();
    if (wf.length < 5 || sf.isEmpty) return _randomSet(rng);
    final hot = _weightedPick(wf, 25, 3, rng);
    final cold =
        _weightedPick(wf, 25, 2, rng, leastFirst: true, exclude: hot.toSet());
    final whites = [...hot, ...cold]..sort();
    final special = _weightedPick(sf, 10, 1, rng).first;
    return [...whites, special];
  }

  /// One white from each of 5 equal number ranges (low to high),
  /// weighted by frequency inside the range, so sets spread out.
  List<int> _balancedSet(Random rng) {
    final wf = _game.whiteFrequency();
    final sf = _game.specialFrequency();
    if (wf.length < 5 || sf.isEmpty) return _randomSet(rng);
    final whites = <int>[];
    final rangeSize = _game.whiteMax / 5;
    for (var band = 0; band < 5; band++) {
      final lo = (band * rangeSize).floor() + 1;
      final hi = band == 4 ? _game.whiteMax : ((band + 1) * rangeSize).floor();
      final bandFreq = Map<int, int>.fromEntries(
          wf.entries.where((e) => e.key >= lo && e.key <= hi));
      if (bandFreq.isEmpty) {
        whites.add(lo + rng.nextInt(hi - lo + 1));
      } else {
        whites.add(_weightedPick(bandFreq, bandFreq.length, 1, rng).first);
      }
    }
    whites.sort();
    final special = _weightedPick(sf, 10, 1, rng).first;
    return [...whites, special];
  }

  List<int> _setForMode(Random rng) {
    switch (_mode) {
      case 'frequent':
        return _frequentSet(rng);
      case 'longest':
        return _longestSet(rng);
      case 'mix':
        return _mixSet(rng);
      case 'balanced':
        return _balancedSet(rng);
      default:
        return _randomSet(rng);
    }
  }

  static const _modeNotes = <String, String>{
    'frequent':
        '"Seen more often" = most frequently drawn balls in the loaded '
            'archive. It does not make a win more likely.',
    'longest':
        '"Longest wait" = least frequently drawn balls in the loaded '
            'archive. Being "due" is a myth — it does not make a win '
            'more likely.',
    'mix':
        '"Hot + Cold mix" = 3 most frequent + 2 longest-wait balls. '
            'It does not make a win more likely.',
    'balanced':
        '"Balanced" = one ball from each number range, low to high. '
            'It does not make a win more likely.',
  };

  void _generate() {
    final rng = Random.secure();
    final previous = _sets.map((s) => s.join(',')).toSet();
    final sets = <List<int>>[];
    var attempts = 0;
    // 5 distinct sets, low overlap (<=2 shared whites between any two),
    // and never repeat a set from the previous batch. Relax overlap
    // only if a narrow mode cannot satisfy it.
    while (sets.length < 5 && attempts < 600) {
      attempts++;
      final set = _setForMode(rng);
      final key = set.join(',');
      if (previous.contains(key)) continue;
      if (sets.any((s) => s.join(',') == key)) continue;
      final maxOverlap = attempts < 300 ? 2 : 3;
      final tooSimilar = sets.any((s) =>
          s.take(5).toSet().intersection(set.take(5).toSet()).length >
          maxOverlap);
      if (tooSimilar) continue;
      sets.add(set);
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
                      DropdownMenuItem(
                          value: 'longest', child: Text('Longest wait')),
                      DropdownMenuItem(
                          value: 'mix', child: Text('Hot + Cold mix')),
                      DropdownMenuItem(
                          value: 'balanced', child: Text('Balanced')),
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
          if (_modeNotes.containsKey(_mode))
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                _modeNotes[_mode]!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12),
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
