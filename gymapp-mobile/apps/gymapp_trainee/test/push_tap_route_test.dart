import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainee/core/push_tap_navigator.dart';

void main() {
  test('a tapped push with an app route opens it', () {
    expect(pushTapRoute({'_tapped': true, 'type': 'session_recap', 'route': '/more/exercise-progress/session/s1'}),
        '/more/exercise-progress/session/s1');
  });

  test('untapped messages, missing or external routes open nothing', () {
    expect(pushTapRoute({'route': '/plan'}), isNull);
    expect(pushTapRoute({'_tapped': true}), isNull);
    expect(pushTapRoute({'_tapped': true, 'route': 'https://evil.example'}), isNull);
    expect(pushTapRoute(null), isNull);
  });
}
