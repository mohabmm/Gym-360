import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/settings/presentation/screens/branding_screen.dart';
import 'package:gymapp_gym/features/settings/presentation/screens/gym_profile_screen.dart';
import 'package:gymapp_gym/features/settings/presentation/screens/notification_settings_screen.dart';

import '../../helpers/desk_server.dart';
import '../../helpers/memory_boxes.dart';
import '../../integration/helpers/test_api_client.dart';

final _gym = ApiEndpoints.gymById(kGym);
final _branding = ApiEndpoints.gymBranding(kGym);
const _notifications = ApiEndpoints.notificationPreferences;

void main() {
  useMemoryBoxes([StorageKeys.gymBox, StorageKeys.planFeaturesBox, StorageKeys.settingsBox]);
  _profileTests();
  _brandingTests();
  _notificationTests();
}

void _profileTests() {
  testWidgets('the gym profile shows the name, phone, email and address the gym registered', (tester) async {
    final server = DeskServer()
      ..answersGet(_gym, {
        'id': kGymId,
        'ownerId': 'o-1',
        'name': 'First Gym',
        'address': {'street': 'شارع التسعين', 'city': 'القاهرة الجديدة', 'state': 'القاهرة', 'country': 'EG', 'zipCode': '11835'},
        'contact': {'email': 'desk@firstgym.eg', 'phone': '+201001234567', 'website': null},
        'gymCode': 'FG01',
        'status': 'active',
        'amenities': <String>[],
        'branding': null,
        'createdAt': '2026-01-01T00:00:00Z',
      });
    await server.open(tester, const GymProfileScreen(), role: 'owner');

    for (final text in ['First Gym', 'desk@firstgym.eg', 'شارع التسعين, القاهرة الجديدة']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.textContaining('+201001234567'), findsOneWidget);
  });

  // It said "this account is not linked to a gym, ask the owner to add you" with the
  // internet down.
  testWidgets('a gym that did not load is an error to try again, not an account with no gym', (tester) async {
    final server = DeskServer()..refusesGet(_gym, 503, 'SERVER_ERROR');
    await server.open(tester, const GymProfileScreen());

    expect(find.text('هذا الحساب غير مرتبط بجيم'), findsNothing);
    expect(find.text('خطأ في التحميل'), findsOneWidget);
    expect(find.text('تسجيل الخروج'), findsOneWidget, reason: 'nobody is stuck in the app');
  });
}

Future<void> _typeLogo(WidgetTester tester, String url) async {
  await tester.tap(find.text('تحديث الشعار'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), url);
  await tester.tap(find.text('حفظ'));
  await tester.pumpAndSettle();
}

void _brandingTests() {
  const logo = 'firstgym.eg/logo.png';

  testWidgets("a new logo keeps the gym's own colours and cover", (tester) async {
    final server = DeskServer()
      ..answersGet(_branding, {'logoUrl': null, 'primaryColor': '#C41E3A', 'secondaryColor': '#0D0D0D', 'coverPhotoUrl': 'cover.jpg'})
      ..acceptsPut(_branding);
    await server.open(tester, const BrandingScreen(), role: 'owner');
    expect(find.text('#C41E3A'), findsOneWidget);
    await _typeLogo(tester, logo);

    expect(server.lastSent, {'logoUrl': logo, 'primaryColor': '#C41E3A', 'secondaryColor': '#0D0D0D', 'coverPhotoUrl': 'cover.jpg'});
    expect(find.text('تم تحديث الشعار'), findsOneWidget);
  });

  // The server answers 404 for a gym that has never set any branding.
  testWidgets('a gym with no branding yet can set its first logo, and no colours are made up for it', (tester) async {
    for (final never in [true, false]) {
      final server = DeskServer()..acceptsPut(_branding);
      never
          ? server.refusesGet(_branding, 404, 'Gyms.NotFound')
          : server.answersGet(_branding, {'logoUrl': null, 'primaryColor': null, 'secondaryColor': null, 'coverPhotoUrl': null});
      await server.open(tester, BrandingScreen(key: ValueKey(never)), role: 'owner');
      await _typeLogo(tester, logo);

      expect(server.writes, ['PUT $_branding'], reason: 'never set: $never');
      expect(server.lastSent, {'logoUrl': logo, 'primaryColor': null, 'secondaryColor': null, 'coverPhotoUrl': null});
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a logo the plan does not allow is not reported as updated', (tester) async {
    final server = DeskServer()
      ..answersGet(_branding, {'logoUrl': null, 'primaryColor': '#C41E3A', 'secondaryColor': null, 'coverPhotoUrl': null})
      ..refusesPut(_branding, 403, 'PLAN.FEATURE_NOT_AVAILABLE');
    await server.open(tester, const BrandingScreen(), role: 'owner');
    await _typeLogo(tester, logo);

    expect(find.text('تم تحديث الشعار'), findsNothing);
    expect(find.text('الخاصية دي مش مفعّلة للجيم.'), findsOneWidget);
  });
}

/// NotificationPreferencesResponse: the types in the enum's own spelling.
Map<String, dynamic> _preferences() => {
      'userId': kDeskId,
      'gymId': kGymId,
      'preferences': [
        {'notificationType': 'PaymentReceived', 'pushEnabled': false, 'inAppEnabled': false},
        {'notificationType': 'Announcement', 'pushEnabled': true, 'inAppEnabled': true},
      ],
      'quietHoursStart': '23:00:00',
      'quietHoursEnd': '08:00:00',
    };

void _notificationTests() {
  const save = 'حفظ الإعدادات';

  testWidgets('the switches show what was saved, and saving sends them with the quiet hours kept', (tester) async {
    final server = DeskServer()
      ..answersGet(_notifications, _preferences())
      ..acceptsPut(_notifications);
    await server.open(tester, const NotificationSettingsScreen());
    expect(tester.widgetList<Switch>(find.byType(Switch)).map((s) => s.value), [true, false, true, true]);

    await tester.tap(find.text('الإعلانات'));
    await tester.tap(find.text(save));
    await tester.pumpAndSettle();

    final sent = server.lastSent!;
    final on = {for (final p in sent['preferences'] as List) (p as Map)['notificationType']: p['pushEnabled']};
    expect(on, {'general': true, 'paymentReceived': false, 'packageLow': true, 'announcement': false});
    expect((sent['quietHoursStart'], sent['quietHoursEnd']), ('23:00:00', '08:00:00'));
    expect(find.text('تم حفظ الإعدادات'), findsOneWidget);
  });

  // It showed made-up switches, and "save" then wrote them over the real ones.
  testWidgets('settings that did not load are an error, with nothing to save over', (tester) async {
    final server = DeskServer()..refusesGet(_notifications, 500, 'SERVER_ERROR');
    await server.open(tester, const NotificationSettingsScreen());

    expect(find.byType(Switch), findsNothing);
    expect(find.text(save), findsNothing);

    server.api.adapter.recorded.clear();
    await tester.tap(find.byType(AppButton));
    await tester.pumpAndSettle();
    expect(server.reads, [_notifications], reason: 'try again asks the server again');
  });

  testWidgets('a refused save says why in Arabic and not that it was saved', (tester) async {
    final server = DeskServer()
      ..answersGet(_notifications, _preferences())
      ..refusesPut(_notifications, 500, 'SERVER_ERROR');
    await server.open(tester, const NotificationSettingsScreen());
    await tester.tap(find.text(save));
    await tester.pumpAndSettle();

    expect(find.text('حصلت مشكلة في السيرفر. جرّب تاني بعد شوية.'), findsOneWidget);
    expect(find.text('تم حفظ الإعدادات'), findsNothing);
  });
}
