// Data models mirroring lotterymigo.com/data/draws.json and jackpots.json.
// Draw numbers are NEVER invented here: they come from the live site JSON
// or from the bundled sample copied verbatim from that same file.

class Draw {
  final String date; // YYYY-MM-DD
  final List<int> whites;
  final int special;
  final int? multiplier;

  const Draw({
    required this.date,
    required this.whites,
    required this.special,
    this.multiplier,
  });

  factory Draw.fromJson(Map<String, dynamic> j) => Draw(
        date: j['date'] as String,
        whites: (j['whites'] as List).map((e) => e as int).toList(),
        special: j['special'] as int,
        multiplier: j['multiplier'] as int?,
      );

  Map<String, dynamic> toJson() => {
        'date': date,
        'whites': whites,
        'special': special,
        'multiplier': multiplier,
      };

  /// All balls in display order: 5 whites + the special ball.
  List<int> get allBalls => [...whites, special];
}

class GameData {
  final String key; // POWERBALL / MEGAMILLIONS
  final String name;
  final String latestDrawDate;
  final int drawCount;
  final List<Draw> draws; // newest first

  const GameData({
    required this.key,
    required this.name,
    required this.latestDrawDate,
    required this.drawCount,
    required this.draws,
  });

  factory GameData.fromJson(String key, Map<String, dynamic> j) => GameData(
        key: key,
        name: j['name'] as String? ?? key,
        latestDrawDate: j['latestDrawDate'] as String? ?? '',
        drawCount: j['drawCount'] as int? ?? 0,
        draws: ((j['draws'] as List?) ?? [])
            .map((e) => Draw.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  // Game rules (match the website / official games).
  int get whiteCount => 5;
  int get whiteMax => key == 'POWERBALL' ? 69 : 70;
  int get specialMax => key == 'POWERBALL' ? 26 : 25;
  String get specialLabel => key == 'POWERBALL' ? 'Powerball' : 'Mega Ball';
  String get displayName =>
      key == 'POWERBALL' ? 'Powerball' : 'Mega Millions';

  /// Frequency of every white ball across the loaded draws.
  Map<int, int> whiteFrequency() {
    final freq = <int, int>{};
    for (final d in draws) {
      for (final n in d.whites) {
        freq[n] = (freq[n] ?? 0) + 1;
      }
    }
    return freq;
  }

  Map<int, int> specialFrequency() {
    final freq = <int, int>{};
    for (final d in draws) {
      freq[d.special] = (freq[d.special] ?? 0) + 1;
    }
    return freq;
  }
}

class JackpotInfo {
  final String jackpot;
  final String cashValue;
  final String nextDrawDate;

  const JackpotInfo({
    required this.jackpot,
    required this.cashValue,
    required this.nextDrawDate,
  });

  factory JackpotInfo.fromJson(Map<String, dynamic> j) => JackpotInfo(
        jackpot: j['jackpot'] as String? ?? '—',
        cashValue: j['cashValue'] as String? ?? '—',
        nextDrawDate: j['nextDrawDate'] as String? ?? '',
      );
}
