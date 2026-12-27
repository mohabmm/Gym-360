import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

class _NoNetwork extends Fake implements ApiClient {}

/// The line under a story's photos: the weight, the weeks, whichever there is.
void main() {
  String result(int weeks, double? kg, {bool arabic = true}) => SuccessStoryStrings(arabic)
      .result(SuccessStoryModel(id: 's', status: SuccessStoryStatus.approved, weeks: weeks, weightChangeKg: kg, beforePhotoUrl: '', afterPhotoUrl: ''));

  test('weight and weeks, counted the Arabic way', () {
    expect(result(12, -9), '−9 كجم في 12 أسبوع');
    expect(result(4, 2.5), '+2.5 كجم في 4 أسابيع');
    expect(result(2, null), 'أسبوعين تمرين');
    expect(result(8, 0), '8 أسابيع تمرين');
  });

  test('photos less than a week apart never read "0 weeks"', () {
    expect(result(0, -1), '−1 كجم');
    expect(result(0, null), isEmpty);
    expect((result(0, -1, arabic: false), result(0, null, arabic: false)), ('−1 kg', ''));
  });

  test('English counts one week as one', () {
    expect((result(1, -1, arabic: false), result(1, null, arabic: false)), ('−1 kg in 1 week', '1 week of training'));
  });

  testWidgets('a story with neither has no empty line above the name', (tester) async {
    const story = SuccessStoryModel(id: 's', status: SuccessStoryStatus.pending, weeks: 0, beforePhotoUrl: '', afterPhotoUrl: '');
    await tester.pumpWidget(MaterialApp(
      home: BeforeAfterTile(story: story, client: _NoNetwork(), strings: const SuccessStoryStrings(true)),
    ));

    expect(find.text(''), findsNothing);
    expect(find.text('عضو في الجيم'), findsOneWidget);
  });
}
