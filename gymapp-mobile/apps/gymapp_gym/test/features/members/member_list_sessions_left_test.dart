import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/billing/presentation/providers/billing_provider.dart';
import 'package:gymapp_gym/features/members/presentation/providers/members_provider.dart';
import 'package:gymapp_gym/features/members/presentation/screens/member_list_screen.dart';

import '../../helpers/desk_fixtures.dart';
import '../../helpers/phone.dart';

const _twoMembers = PaginatedResult(
  items: [longMember, shortMember],
  meta: PaginationMeta(totalCount: 2, pageSize: 20, currentPage: 1, totalPages: 1),
);

Future<void> _pumpList(WidgetTester tester, List<SessionPackageModel> running) => pumpOnPhone(
      tester,
      const MemberListScreen(),
      overrides: [
        membersProvider.overrideWith((ref) async => _twoMembers),
        activePackagesProvider.overrideWith((ref) async => running),
      ],
      phone: const PhoneSetup(size: androidPhone, textScale: 1),
    );

void main() {
  testWidgets('a member with a running package shows how many sessions are left', (tester) async {
    await _pumpList(tester, [runningPackage(total: 12, left: 3)]);

    expect(find.text('باقي 3 حصص'), findsOneWidget);
    expect(find.byKey(const ValueKey('member-sessions-left-member-long')), findsOneWidget);
    expect(find.byKey(const ValueKey('member-sessions-left-member-short')), findsNothing);
  });

  testWidgets('the list still shows when the packages could not be loaded', (tester) async {
    await pumpOnPhone(tester, const MemberListScreen(), overrides: [
      membersProvider.overrideWith((ref) async => _twoMembers),
      activePackagesProvider.overrideWith((ref) async => throw Exception('down')),
    ]);

    expect(find.text('منى علي'), findsOneWidget);
    expect(find.textContaining('باقي'), findsNothing);
  });

  test('a used-up package is not a running one', () {
    final byMember = runningPackageByMember([runningPackage(left: 0), runningPackage(id: 'p2', left: 4)]);

    expect(byMember[longMember.id]?.id, 'p2');
  });

  test('the status reads the same whatever case the API sends', () {
    expect(memberStatusLabel('Active', isArabic: true).$1, 'نشط');
    expect(memberStatusLabel('frozen', isArabic: true).$1, 'مجمد');
    expect(memberStatusLabel(null, isArabic: false).$1, 'Active');
  });
}
