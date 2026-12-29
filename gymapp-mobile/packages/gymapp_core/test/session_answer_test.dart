import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

void main() {
  // The older app sent any number from 1 to 10 from a slider; the coach reads one of four words.
  test('any effort from 1 to 10 reads as one of the four words the member picks from', () {
    final words = [for (var e = 1; e <= 10; e++) SessionFeel.of(e)!.ar];

    expect(words, ['سهلة', 'سهلة', 'سهلة', 'كويسة', 'كويسة', 'صعبة', 'صعبة', 'نار', 'نار', 'نار']);
    expect(SessionFeel.of(null), isNull);
  });
}
