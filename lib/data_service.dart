// Data loading: live lotterymigo.com JSON first, bundled sample as fallback.
// The bundled sample is a verbatim copy of the most recent 60 draws per game
// from the site's own data file — no numbers are invented anywhere.

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'models.dart';

class DataService {
  static const drawsUrl = 'https://www.lotterymigo.com/data/draws.json';
  static const jackpotsUrl = 'https://www.lotterymigo.com/data/jackpots.json';

  /// Returns (games, usedLiveData). Tries the live endpoints with a short
  /// timeout; falls back to the bundled sample when offline or on error.
  static Future<({Map<String, GameData> games, bool live})> loadDraws() async {
    try {
      final res = await http
          .get(Uri.parse(drawsUrl))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        return (games: _parseDraws(jsonDecode(res.body)), live: true);
      }
    } catch (_) {
      // Offline / unreachable: fall through to bundled data.
    }
    final raw = await rootBundle.loadString('assets/data/sample_draws.json');
    return (games: _parseDraws(jsonDecode(raw)), live: false);
  }

  static Map<String, GameData> _parseDraws(Map<String, dynamic> json) {
    final gamesJson = json['games'] as Map<String, dynamic>;
    return {
      for (final e in gamesJson.entries)
        e.key: GameData.fromJson(e.key, e.value as Map<String, dynamic>),
    };
  }

  static Future<({Map<String, JackpotInfo> jackpots, bool live})>
      loadJackpots() async {
    try {
      final res = await http
          .get(Uri.parse(jackpotsUrl))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        return (jackpots: _parseJackpots(jsonDecode(res.body)), live: true);
      }
    } catch (_) {
      // fall through
    }
    final raw =
        await rootBundle.loadString('assets/data/sample_jackpots.json');
    return (jackpots: _parseJackpots(jsonDecode(raw)), live: false);
  }

  static Map<String, JackpotInfo> _parseJackpots(Map<String, dynamic> json) {
    final gamesJson = json['games'] as Map<String, dynamic>;
    return {
      for (final e in gamesJson.entries)
        e.key: JackpotInfo.fromJson(e.value as Map<String, dynamic>),
    };
  }
}
