import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/friendly_error.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/scheduling/data/models/scheduling_requests.dart';
import 'package:gymapp_trainee/features/scheduling/data/repositories/scheduling_repository.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/screens/book_session_screen.dart';

import '../../phone/phone_harness.dart';
import '../home/journey_fixtures.dart';

const _taken = ApiException(message: 'Session already booked', statusCode: 409, errorCode: 'Scheduling.SessionAlreadyBooked');

/// The coach's week with 10:00 free tomorrow, on a server where someone else books it first.
/// Tomorrow, not today: the screen rightly hides today's 10:00 once that hour has passed.
class _Desk extends Fake implements SchedulingRepository {
  int weekLoads = 0;

  @override
  Future<WeeklyAvailabilityModel> getWeeklyAvailability(WeeklyAvailabilityQuery query) async {
    weekLoads++;
    final tomorrow = DateUtils.addDaysToDate(DateUtils.dateOnly(DateTime.now()), 1);
    const free = WeekSlotModel(startTime: '10:00:00', endTime: '11:00:00', status: WeekSlotStatus.available);
    return WeeklyAvailabilityModel(
      trainerId: query.trainerId,
      gymId: query.gymId,
      startDate: query.startDate,
      endDate: query.endDate,
      sessionDurationMinutes: 60,
      bufferMinutes: 0,
      days: [DayAvailabilityModel(date: tomorrow, dayOfWeek: 'Tomorrow', isOffDay: false, isBlocked: false, slots: const [free])],
    );
  }

  @override
  Future<String> bookSession(BookSessionRequest request) async => throw _taken;
}

void main() {
  // "Try again in a bit" never helps here: the time stays taken.
  for (final (locale, says) in const [
    ('ar', 'الميعاد ده اتحجز. اختار ميعاد تاني.'),
    ('en', 'This time was just taken. Pick another.'),
  ]) {
    testWidgets('booking a time someone else just took says to pick another and loads the week again ($locale)',
        (tester) async {
      final desk = _Desk();
      await PhoneScene(
        const BookSessionScreen(),
        locale: Locale(locale),
        overrides: [
          authProvider.overrideWith(SignedInMember.new),
          schedulingRepositoryProvider.overrideWithValue(desk),
          activePackagesProvider.overrideWith((ref) async => const [runningPackage]),
          mySessionsAllProvider.overrideWith((ref) async => const <SessionModel>[]),
        ],
      ).show(tester, Phone.iphone);
      final loadsBefore = desk.weekLoads;

      await tester.tap(find.text('10:00'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(find.text(says), findsOneWidget);
      expect(desk.weekLoads, loadsBefore + 1, reason: 'the taken time must stop showing as free');
    });
  }

  test('any other booking failure keeps the usual plain wording', () {
    const broken = ApiException(message: 'Internal error', statusCode: 500);

    expect(bookingFailureText(broken, isArabic: true), friendlyError(broken, isArabic: true));
  });
}
