import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_gym/features/pt/presentation/widgets/pt_desk_home.dart';

import '../helpers/demo_path.dart';
import '../helpers/phone.dart';

/// Every demo-path screen on a small iPhone, a common Android and a current iPhone, in Arabic
/// and English, with the text size turned up. A row that runs off the screen fails the test.
void main() {
  testScreensFitPhones(demoPathScreens, overrides: demoPathOverrides);

  testWidgets('the owner numbers under the home tiles fit a small phone', (tester) async {
    await pumpOnPhone(tester, const PtDeskHome(), overrides: demoPathOverrides);

    await tester.scrollUntilVisible(find.text('الحصص المسجلة'), 200);
    await tester.pumpAndSettle();

    expect(find.text('1234'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
