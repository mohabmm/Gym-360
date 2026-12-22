import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/finished_packages.dart';

void main() {
  test('Arabic session counts use the right form of the noun', () {
    expect([1, 2, 3, 10, 11, 12].map(sessionsAr), ['حصة واحدة', 'حصتين', '3 حصص', '10 حصص', '11 حصة', '12 حصة']);
  });
}
