import 'package:flutter_test/flutter_test.dart';

/// Lets a mocked HTTP call finish and its answer reach the screen: the call alone schedules no
/// frame, so `pumpAndSettle` would return before it.
Future<void> letNetworkAnswer(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
  await tester.pumpAndSettle();
}
