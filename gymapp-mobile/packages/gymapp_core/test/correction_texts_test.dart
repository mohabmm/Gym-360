import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/date_symbol_data_local.dart';

/// D-21: a package or a session that was put right is not hidden; everybody reads what was done.
void main() {
  setUpAll(initializeDateFormatting);

  SessionPackageModel package(Map<String, Object?> change) => SessionPackageModel.fromJson({
        'id': 'p-1', 'status': 'Cancelled', 'totalSessions': 10, 'remainingSessions': 0, 'cancelledSessions': 7,
        'cancelledAt': '${DateTime.now().year}-12-29T12:00:00.000', ...change,
      });

  test('a package whose rest was cancelled says how many sessions and when', () {
    expect(cancelledRestText(package({}), isArabic: true), 'اتلغى الباقي · 7 حصص · 29 ديسمبر');
    expect(cancelledRestText(package({}), isArabic: false), 'The rest was cancelled · 7 sessions · 29 Dec');
    expect(package({}).takenSessions, 3);
  });

  test('one nobody trained on was cancelled whole, and is never renewed', () {
    final untouched = package({'cancelledSessions': 10});
    expect(cancelledRestText(untouched, isArabic: true), startsWith('الباقة اتلغت · 10 حصص'));
    expect((untouched.wasNeverUsed, package({}).wasNeverUsed), (true, false));
  });

  test('a session taken back says who and when; the name only where the server gives it', () {
    final day = DateTime(DateTime.now().year, 12, 29);
    expect(takenBackText(SessionTakenBackModel(at: day, byName: 'نهى سمير'), isArabic: true), 'اترجّعت · \u2068نهى سمير\u2069 · 29 ديسمبر');
    expect(takenBackText(SessionTakenBackModel(at: day), isArabic: true), 'اترجّعت · الاستقبال · 29 ديسمبر');
    expect(takenBackText(SessionTakenBackModel(at: day, byCoach: true), isArabic: true), 'اترجّعت · الكابتن · 29 ديسمبر');
  });

  test('the reason is what the desk wrote, or the words of the member who objected', () {
    expect(takenBackReason(const SessionTakenBackModel(reason: 'اليوم غلط'), isArabic: true), 'السبب: اليوم غلط');
    expect(takenBackReason(const SessionTakenBackModel(afterObjection: true, reason: 'ماحضرتش'), isArabic: true), 'بعد اعتراض العضو: ماحضرتش');
    expect(takenBackReason(const SessionTakenBackModel(), isArabic: true), isNull);
  });
}
