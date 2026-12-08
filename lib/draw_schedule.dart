// Draw schedule: real draw days/times for both games, DST-aware ET.
// Powerball: Mon / Wed / Sat, ~10:59 PM ET.
// Mega Millions: Tue / Fri, ~11:00 PM ET.
// All instants are computed in UTC and converted to local time at the
// call site, so countdowns and local notifications land on the real draw.

/// Draw weekdays (DateTime.weekday: Mon=1 .. Sun=7) and draw time (ET).
class _GameSchedule {
  const _GameSchedule(this.weekdays, this.hour, this.minute);
  final List<int> weekdays;
  final int hour;
  final int minute;
}

const _schedules = <String, _GameSchedule>{
  'POWERBALL': _GameSchedule([DateTime.monday, DateTime.wednesday, DateTime.saturday], 22, 59),
  'MEGAMILLIONS': _GameSchedule([DateTime.tuesday, DateTime.friday], 23, 0),
};

/// US Eastern DST: second Sunday of March 07:00 UTC → first Sunday of
/// November 06:00 UTC.
DateTime _dstStartUtc(int year) {
  final march1 = DateTime.utc(year, 3, 1);
  final toFirstSunday = (DateTime.sunday - march1.weekday) % 7;
  final secondSunday = march1.add(Duration(days: toFirstSunday + 7));
  return DateTime.utc(year, 3, secondSunday.day, 7);
}

DateTime _dstEndUtc(int year) {
  final nov1 = DateTime.utc(year, 11, 1);
  final toFirstSunday = (DateTime.sunday - nov1.weekday) % 7;
  final firstSunday = nov1.add(Duration(days: toFirstSunday));
  return DateTime.utc(year, 11, firstSunday.day, 6);
}

bool _isEasternDst(DateTime utc) {
  final start = _dstStartUtc(utc.year);
  final end = _dstEndUtc(utc.year);
  return !utc.isBefore(start) && utc.isBefore(end);
}

/// ET offset in hours for a given UTC instant (-4 in DST, -5 otherwise).
int easternOffsetHours(DateTime utc) => _isEasternDst(utc) ? -4 : -5;

/// The UTC instant of a draw on an ET calendar date (year/month/day in ET).
DateTime _drawInstantUtc(DateTime etDate, int hour, int minute) {
  // First pass with EST, then correct if the instant falls in DST.
  var offset = -5;
  var utc = DateTime.utc(etDate.year, etDate.month, etDate.day, hour, minute)
      .subtract(Duration(hours: offset));
  offset = easternOffsetHours(utc);
  return DateTime.utc(etDate.year, etDate.month, etDate.day, hour, minute)
      .subtract(Duration(hours: offset));
}

/// Next draw instant (UTC) for [gameKey] after [now] (defaults to now).
DateTime nextDrawInstant(String gameKey, [DateTime? now]) {
  final schedule = _schedules[gameKey];
  if (schedule == null) {
    throw ArgumentError('Unknown game: $gameKey');
  }
  final nowUtc = (now ?? DateTime.now()).toUtc();
  // "Today" in ET.
  final etNow = nowUtc.add(Duration(hours: easternOffsetHours(nowUtc)));
  final etToday = DateTime(etNow.year, etNow.month, etNow.day);
  for (var i = 0; i < 8; i++) {
    final day = etToday.add(Duration(days: i));
    if (!schedule.weekdays.contains(day.weekday)) continue;
    final instant = _drawInstantUtc(day, schedule.hour, schedule.minute);
    if (instant.isAfter(nowUtc)) return instant;
  }
  throw StateError('No draw found in the next 8 days for $gameKey');
}

/// Next draw instant in local time (convenience for the countdown).
DateTime nextDrawLocal(String gameKey, [DateTime? now]) =>
    nextDrawInstant(gameKey, now).toLocal();

/// Draw time label, e.g. "10:59 PM ET" / "11:00 PM ET".
String drawTimeLabel(String gameKey) {
  final s = _schedules[gameKey];
  if (s == null) return '';
  final hour12 = s.hour > 12 ? s.hour - 12 : s.hour;
  final minute = s.minute.toString().padLeft(2, '0');
  return '$hour12:$minute PM ET';
}

/// Upcoming draws for the next [days] days: (gameKey, draw instant UTC).
List<({String gameKey, DateTime instantUtc})> upcomingDraws({
  int days = 14,
  DateTime? now,
}) {
  final start = (now ?? DateTime.now()).toUtc();
  final out = <({String gameKey, DateTime instantUtc})>[];
  for (final key in _schedules.keys) {
    var from = start;
    for (var i = 0; i < 8; i++) {
      final next = nextDrawInstant(key, from);
      if (next.difference(start).inDays >= days) break;
      out.add((gameKey: key, instantUtc: next));
      from = next.add(const Duration(minutes: 1));
    }
  }
  out.sort((a, b) => a.instantUtc.compareTo(b.instantUtc));
  return out;
}
