// Favorites: save generated sets locally (SharedPreferences).
// Local-only for now; Firebase Auth/Firestore sync is the next step
// (see README) once the Firebase project is created.

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  static const _key = 'favorite_sets';
  // Each entry: {"game": "POWERBALL", "numbers": [..5 whites.., special]}
  List<Map<String, dynamic>> _favorites = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) {
      setState(() {
        _favorites = (jsonDecode(raw) as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      });
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(_favorites));
  }

  Future<void> _remove(int index) async {
    setState(() => _favorites.removeAt(index));
    await _save();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Favorites')),
      body: Column(
        children: [
          const DisclaimerBanner(),
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Saved sets live on this phone for now. '
              'Tap the heart on any set in the Generator tab to save it here.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12),
            ),
          ),
          if (_favorites.isEmpty)
            const Expanded(
              child: Center(
                child: Text('No saved sets yet.\nGenerate numbers, then save them here.'),
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                itemCount: _favorites.length,
                itemBuilder: (context, i) {
                  final fav = _favorites[i];
                  final numbers =
                      (fav['numbers'] as List).map((e) => e as int).toList();
                  return Card(
                    margin:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: ListTile(
                      title: Row(
                        children: [
                          for (final n in numbers.sublist(0, 5)) ...[
                            Ball(n, size: 30),
                            const SizedBox(width: 4),
                          ],
                          const SizedBox(width: 6),
                          Ball(numbers[5],
                              special: true,
                              size: 30,
                              gameKey: fav['game'] as String?),
                        ],
                      ),
                      subtitle: Text('${fav['game']}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () => _remove(i),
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
