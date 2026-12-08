// Smoke test: the app boots and shows the Home tab with the LotteryMigo
// title and the play-responsibly disclaimer.

import 'package:flutter_test/flutter_test.dart';

import 'package:lotterymigo/main.dart';

void main() {
  testWidgets('App boots with Home tab', (WidgetTester tester) async {
    await tester.pumpWidget(const LotteryMigoApp());
    await tester.pump();
    expect(find.text('LotteryMigo'), findsWidgets);
    expect(find.text('Home'), findsOneWidget);
    expect(find.textContaining('play responsibly'), findsWidgets);
  });
}
