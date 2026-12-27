import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/settings/data/repositories/settings_repository.dart';
import 'package:gymapp_trainee/features/settings/presentation/providers/settings_providers.dart';
import 'package:gymapp_trainee/features/settings/presentation/screens/settings_screen.dart';

import '../../phone/phone_harness.dart';

class _BrokenServer extends Fake implements SettingsRepository {
  @override
  Future<Map<String, dynamic>> downloadMyData() async =>
      throw const ApiException(message: 'MissingPluginException(getTemporaryDirectory)', statusCode: 500);
}

void main() {
  // The member used to read the text of the exception in the snackbar.
  for (final (locale, download, says) in const [
    ('ar', 'تنزيل بياناتي', 'ماقدرناش نجهّز بياناتك دلوقتي. جرّب تاني بعد شوية.'),
    ('en', 'Download My Data', "We couldn't prepare your data right now. Please try again in a bit."),
  ]) {
    testWidgets('a data download that fails says so in plain words ($locale)', (tester) async {
      await PhoneScene(const SettingsScreen(), locale: Locale(locale), overrides: [
        authProvider.overrideWith(SignedInMember.new),
        themeModeProvider.overrideWith((ref) => ThemeMode.light),
        unitSystemProvider.overrideWith((ref) => UnitSystem.metric),
        testModeProvider.overrideWith((ref) => false),
        settingsRepositoryProvider.overrideWithValue(_BrokenServer()),
      ]).show(tester, Phone.iphone);

      await tester.scrollUntilVisible(find.text(download), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text(download));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(find.text(says), findsOneWidget);
      expect(find.textContaining('MissingPluginException'), findsNothing);
    });
  }
}
