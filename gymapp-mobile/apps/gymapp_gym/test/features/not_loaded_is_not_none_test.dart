import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';
import 'package:gymapp_gym/features/billing/data/package_sheet_parser.dart';
import 'package:gymapp_gym/features/billing/data/package_sheet_reader.dart';

import '../helpers/desk_app.dart';
import '../helpers/gym_answers.dart';
import '../integration/helpers/test_api_client.dart';

final _trainers = ApiEndpoints.gymTrainers(kGym);
const _again = 'إعادة المحاولة';

/// A price sheet with the size the gym sells already (12) and one it does not (30).
class _Sheet implements PackageSheetReader {
  @override
  Future<List<ScannedPackage>> read(String imagePath) async => const [
        ScannedPackage(name: '12 حصة', sessions: 12, totalPrice: 1800),
        ScannedPackage(name: '30 حصة', sessions: 30, totalPrice: 3650),
      ];
}

/// A list that did not load looked the same as an empty one, and the desk acted on it.
void main() {
  useDeskPhone();
  _paymentTests();
  _sheetTests();
  _homeTests();
  _programTests();
  _ratingTests();
}

void _paymentTests() {
  testWidgets('a payment for sessions: coaches that did not load are not "no coaches", and load on the next try', (tester) async {
    final app = DeskApp(tester)..server.refusesGet(_trainers, 503, 'DOWN');
    await app.open(RoutePaths.recordPayment);
    await app.tapText('باقة حصص');
    expect(find.text('تعذر تحميل المدربين'), findsOneWidget);

    app.server.api.adapter.instead(_trainers).get([coachJson(app.words)]);
    await app.tapText(_again);
    await app.tap(find.widgetWithText(DropdownButtonFormField<String>, 'المدرب'));
    expect(find.text('عمر سعيد'), findsWidgets);
    await app.close();
  });

  testWidgets('a payment for sessions in a gym with no approved coach says to add one first', (tester) async {
    final app = DeskApp(tester)..server.answersGet(_trainers, [{...coachJson(GymWords.arabic), 'status': 'Pending'}]);
    await app.open(RoutePaths.recordPayment);
    await app.tapText('باقة حصص');
    expect(find.text('لا يوجد مدربون معتمدون. أضف مدربًا أولاً.'), findsOneWidget);
    await app.close();
  });
}

void _sheetTests() {
  // Every row was ticked as new: one press gave the gym a second copy of each package.
  testWidgets("a scanned sheet: when the gym's packages did not load, nothing is ticked as new and the desk is told", (tester) async {
    final app = DeskApp(tester, role: 'owner')
      ..phoneParts.addAll([
        packageSheetReaderProvider.overrideWithValue(_Sheet()),
        sheetScanSupportedProvider.overrideWithValue(true),
        sheetPhotoPickerProvider.overrideWithValue((_) async => '/tmp/sheet.jpg'),
      ])
      ..server.refusesGet(ApiEndpoints.packageTemplates, 503, 'DOWN');
    await app.open(RoutePaths.packageTemplates);
    await app.tap(find.byKey(const Key('packages_scan')));
    await app.tap(find.byKey(const Key('scan_source_gallery')));

    final ticks = tester.widgetList<Checkbox>(find.byType(Checkbox)).map((box) => box.value);
    expect(ticks, [false, false]);
    expect(find.byKey(const Key('scan_sizes_unknown')), findsOneWidget);
    await app.close();
  });
}

void _homeTests() {
  Set<String> ptGym() => {...everyDeskFeature}..remove(FeatureFlagKeys.analytics);
  const notLoaded = 'العدد ما اتحملش. اسحب الشاشة لتحت وجرّب تاني.';

  testWidgets('the home page: a follow-up list that did not load says so, and an empty one does not', (tester) async {
    final app = DeskApp(tester, features: ptGym());
    app.server
      ..refusesGet(ApiEndpoints.packageInterest, 503, 'DOWN')
      ..answersGet(ApiEndpoints.trialsNotConverted, <Object>[]);
    await app.open();
    expect(find.text(notLoaded), findsOneWidget);

    app.server.api.adapter.instead(ApiEndpoints.packageInterest).get(<Object>[]);
    await tester.fling(find.text('للمتابعة اليوم'), const Offset(0, 900), 2000);
    await tester.pumpAndSettle();
    expect(find.text(notLoaded), findsNothing);
    await app.close();
  });

  testWidgets("the owner's numbers that did not load can be asked for again instead of disappearing", (tester) async {
    final app = DeskApp(tester, role: 'owner', features: ptGym())..server.refusesGet(ApiEndpoints.ptDashboard, 503, 'DOWN');
    await app.open();
    expect(find.text('تعذر تحميل أرقام آخر 30 يوم'), findsOneWidget);

    app.server.api.adapter.instead(ApiEndpoints.ptDashboard).get({
      'totals': {'newPaidPackages': 4, 'renewals': 3},
      'coaches': <Object>[],
    });
    await app.tapText(_again);
    expect(find.text('7'), findsOneWidget);
    await app.close();
  });
}

void _programTests() {
  testWidgets("a member's page: the coach's programs that did not load are not hidden", (tester) async {
    final app = DeskApp(tester, features: {...everyDeskFeature, FeatureFlagKeys.ptStarterPlan})
      ..server.refusesGet(ApiEndpoints.planUnlocks, 503, 'DOWN');
    await app.open('/members/$kMemberId');
    expect(find.text('تعذر تحميل برنامج المدرب'), findsOneWidget);

    app.server.api.adapter.instead(ApiEndpoints.planUnlocks).get({
      'coaches': [{'trainerId': kCoachId, 'trainerName': 'كابتن محمود', 'unlocked': false}],
    });
    await app.tapText(_again);
    expect(find.text('كابتن محمود'), findsOneWidget);
    await app.close();
  });
}

void _ratingTests() {
  testWidgets("a coach's ratings that did not load are not a coach nobody rated", (tester) async {
    final ratings = ApiEndpoints.trainerDetailedRatings(const TrainerId(kCoachId));
    final app = DeskApp(tester, role: 'owner')..server.refusesGet(ratings, 503, 'DOWN');
    await app.open('/trainers/$kCoachId');
    expect(find.text('تعذر تحميل التقييمات'), findsOneWidget);

    app.server.api.adapter.instead(ratings).get(<Object>[]);
    await app.tapText(_again);
    expect(find.text('تعذر تحميل التقييمات'), findsNothing);
    await app.close();
  });
}
