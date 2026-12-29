import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

SessionPackageModel _package(int left, int total) =>
    SessionPackageModel(id: 'p', totalSessions: total, remainingSessions: left);

/// Sessions left → packages of that size that count as running low.
bool _isLow(int left, int total) => _package(left, total).isRunningLow;

void main() {
  test('a new package is full, not low, even a 3-session one', () {
    expect([_isLow(3, 3), _isLow(1, 1), _isLow(12, 12)], everyElement(isFalse));
  });

  test('3 or fewer left of a package more than half used is low, and the last session always is', () {
    expect([_isLow(3, 8), _isLow(2, 5), _isLow(1, 12), _isLow(1, 2)], everyElement(isTrue));
  });

  test('after the first session of a small package nobody is asked to renew', () {
    expect([_isLow(3, 4), _isLow(2, 3), _isLow(3, 6)], everyElement(isFalse));
  });

  test('more than 3 left, or nothing left, is not low', () {
    expect([_isLow(4, 8), _isLow(0, 8)], everyElement(isFalse));
  });
}
