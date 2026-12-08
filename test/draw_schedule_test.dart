// Draw-schedule tests: real draw days/times, DST-aware ET conversion.
// Dec 8, 2026 is a Tuesday; Jul 4, 2026 is a Saturday (EDT).

import 'package:flutter_test/flutter_test.dart';
import 'package:lotterymigo/draw_schedule.dart';

void main() {
  test('Powerball next draw after Tue Dec 8 2026 noon UTC', () {
    final now = DateTime.utc(2026, 12, 8, 12, 0);
    // Wed Dec 9, 10:59 PM EST = Thu Dec 10, 03:59 UTC.
    expect(
      nextDrawInstant('POWERBALL', now),
      DateTime.utc(2026, 12, 10, 3, 59),
    );
  });

  test('Mega Millions next draw after Tue Dec 8 2026 noon UTC', () {
    final now = DateTime.utc(2026, 12, 8, 12, 0);
    // Tue Dec 8, 11:00 PM EST = Wed Dec 9, 04:00 UTC.
    expect(
      nextDrawInstant('MEGAMILLIONS', now),
      DateTime.utc(2026, 12, 9, 4, 0),
    );
  });

  test('Powerball draw in July uses EDT (UTC-4)', () {
    final now = DateTime.utc(2026, 7, 4, 12, 0);
    // Sat Jul 4, 10:59 PM EDT = Sun Jul 5, 02:59 UTC.
    expect(
      nextDrawInstant('POWERBALL', now),
      DateTime.utc(2026, 7, 5, 2, 59),
    );
  });

  test('upcomingDraws returns draws in chronological order', () {
    final draws = upcomingDraws(
      days: 14,
      now: DateTime.utc(2026, 12, 8, 12, 0),
    );
    expect(draws.length, greaterThan(4));
    for (var i = 1; i < draws.length; i++) {
      expect(
        draws[i].instantUtc.isAfter(draws[i - 1].instantUtc),
        isTrue,
      );
    }
    expect(draws.first.gameKey, 'MEGAMILLIONS');
  });

  test('drawTimeLabel', () {
    expect(drawTimeLabel('POWERBALL'), '10:59 PM ET');
    expect(drawTimeLabel('MEGAMILLIONS'), '11:00 PM ET');
  });
}
