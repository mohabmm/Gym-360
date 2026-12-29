import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/core/push_routes.dart';

void main() {
  test('pt.starter_plan notifications open the member', () {
    expect(trainerPushRoute({'type': 'new_client_assigned', 'route': '/clients/m-1'}), '/clients/m-1');
    expect(trainerPushRoute({'type': 'plan_programs_unlocked', 'route': '/clients/m-1'}), '/clients/m-1');
  });

  // The phone rang for a client's message, and tapping it did nothing.
  test('a chat message opens the chats, and only the chats', () {
    expect(trainerPushRoute({'type': 'chat_message', 'route': '/more/chat', 'conversationId': 'c-1'}), '/more/chat');
    expect(trainerPushRoute({'type': 'chat_message', 'route': '/more/settings'}), isNull);
    expect(trainerPushRoute({'type': 'chat_message', 'route': '/clients/m-1'}), isNull);
    expect(trainerPushRoute({'type': 'new_client_assigned', 'route': '/more/chat'}), isNull);
  });

  test('other notifications and foreign routes stay put', () {
    expect(trainerPushRoute({'type': 'meal_plan_assigned', 'route': '/more/nutrition/meal-plan'}), isNull);
    expect(trainerPushRoute({'type': 'new_client_assigned', 'route': '/plan'}), isNull);
    expect(trainerPushRoute(null), isNull);
  });

  test('a new rating opens the ratings', () {
    expect(trainerPushRoute({'trainerId': 't-1', 'gymId': 'g-1', 'stars': '5'}), '/more/ratings');
  });

  test('any other notification about one client opens that client', () {
    expect(trainerPushRoute({'type': 'package_low', 'memberId': 'm-1'}), '/clients/m-1');
    expect(trainerPushRoute({'type': 'session_disputed', 'memberId': '3f2504e0-4f89-11d3-9a0c-0305e82c3301'}),
        '/clients/3f2504e0-4f89-11d3-9a0c-0305e82c3301');
    // A routed type whose route is not a client page still falls back to its member.
    expect(trainerPushRoute({'type': 'new_client_assigned', 'route': '/plan', 'memberId': 'm-1'}), '/clients/m-1');
  });

  test("a member's note after a session opens their page at that session", () {
    expect(trainerPushRoute({'type': 'session_note', 'memberId': 'm-1', 'sessionId': 's-1', 'route': '/clients/m-1'}),
        '/clients/m-1?session=s-1');
    expect(trainerPushRoute({'type': 'session_note', 'memberId': 'm-1', 'sessionId': 's&x=/..'}), '/clients/m-1');
    expect(trainerPushRoute({'type': 'package_low', 'memberId': 'm-1', 'sessionId': 's-1'}), '/clients/m-1');
  });

  test('a member id that is not an id is ignored', () {
    expect(trainerPushRoute({'type': 'package_low', 'memberId': ''}), isNull);
    expect(trainerPushRoute({'type': 'package_low', 'memberId': '../settings'}), isNull);
    expect(trainerPushRoute({'type': 'package_low', 'memberId': 7}), isNull);
  });
}
