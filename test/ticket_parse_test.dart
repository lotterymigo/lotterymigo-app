// Ticket-number parsing tests: printed-ticket OCR text in, numbers out.

import 'package:flutter_test/flutter_test.dart';
import 'package:lotterymigo/models.dart';
import 'package:lotterymigo/screens/scanner_screen.dart';

const _pb = GameData(
  key: 'POWERBALL',
  name: 'Powerball',
  latestDrawDate: '2026-11-11',
  drawCount: 2024,
  draws: [],
);

void main() {
  test('parses a plain ticket line', () {
    expect(
      parseTicketNumbers('8 42 45 51 57 Powerball 17', _pb),
      [8, 42, 45, 51, 57, 17],
    );
  });

  test('parses numbers buried in OCR noise', () {
    expect(
      parseTicketNumbers(
        'POWERBALL\nDraw Date: 12/09/2026\n08 42 45 51 57\nPB 17\nGood luck!',
        _pb,
      ),
      [8, 42, 45, 51, 57, 17],
    );
  });

  test('returns null when no valid set is present', () {
    expect(parseTicketNumbers('Good luck! Play responsibly.', _pb), isNull);
    expect(parseTicketNumbers('1 2 3', _pb), isNull);
  });

  test('rejects duplicate whites with no valid set', () {
    expect(parseTicketNumbers('8 8 42 45 51 17', _pb), isNull);
  });
}
