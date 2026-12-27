import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/billing/presentation/providers/billing_provider.dart';
import 'package:gymapp_gym/features/members/presentation/providers/members_provider.dart';
import 'package:gymapp_gym/features/members/presentation/screens/member_list_screen.dart';

import '../../helpers/desk_fixtures.dart';
import '../../helpers/phone.dart';

const _members = PaginatedResult(
  items: [longMember, shortMember],
  meta: PaginationMeta(totalCount: 2, pageSize: 20, currentPage: 1, totalPages: 1),
);

/// The open members list, with the app's state and navigation to drive it.
class _OpenList {
  final WidgetTester tester;
  final ProviderContainer state;
  final GoRouter router;

  _OpenList._(this.tester, this.state, this.router);

  static Future<_OpenList> pump(WidgetTester tester) async {
    await pumpOnPhone(tester, const MemberListScreen(), overrides: [
      membersProvider.overrideWith((ref) async => _members),
      activePackagesProvider.overrideWith((ref) async => const <SessionPackageModel>[]),
    ]);
    final list = tester.element(find.byType(MemberListScreen));
    return _OpenList._(tester, ProviderScope.containerOf(list), GoRouter.of(list));
  }

  String get box => tester.widget<TextField>(find.byType(TextField)).controller!.text;
  MemberFilter get filter => state.read(memberFilterProvider);

  /// Types into the search box and waits out the typing pause.
  Future<void> search(String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> leaveAndComeBack() async {
    router.go('/elsewhere');
    await tester.pumpAndSettle();
    router.go('/');
    await tester.pumpAndSettle();
  }
}

void main() {
  /// The filter outlived the screen: back on the list, the box was empty but the list was
  /// still filtered by the old search.
  for (final filterKept in [false, true]) {
    testWidgets('back on the list the search box shows the search in force (filter kept alive: $filterKept)', (tester) async {
      final list = await _OpenList.pump(tester);
      if (filterKept) list.state.listen(memberFilterProvider, (_, __) {});
      await list.search('sara');
      expect(list.filter.search, 'sara');

      await list.leaveAndComeBack();

      expect(list.box, list.filter.search ?? '');
      expect(list.box, filterKept ? 'sara' : '', reason: 'a fresh visit starts unfiltered');
    });
  }

  testWidgets('a status chip tapped while the search is still being typed is kept', (tester) async {
    final list = await _OpenList.pump(tester);

    await tester.enterText(find.byType(TextField), 'sara');
    await tester.tap(find.widgetWithText(FilterChip, 'نشط'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(list.filter.search, 'sara');
    expect(list.filter.status, AppConstants.memberActive);
  });

  // The gym's memberships have no end date yet, so "Expired" answered with nobody, which reads as
  // "nobody's membership has ended".
  testWidgets('the desk can only filter by what the gym really keeps about a member', (tester) async {
    await _OpenList.pump(tester);

    final chips = tester.widgetList<FilterChip>(find.byType(FilterChip)).map((c) => (c.label as Text).data);

    expect(chips, ['الكل', 'نشط', 'مجمد']);
  });

  group('MemberFilter.withStatus', () {
    test('null clears an active status filter (the "All" chip)', () {
      const frozen = MemberFilter(
        search: 'sara',
        status: AppConstants.memberFrozen,
        page: 3,
      );

      final all = frozen.withStatus(null);

      expect(all.status, isNull);
      expect(all.search, 'sara');
      expect(all.page, 1);
    });

    test('switching status keeps the search text', () {
      const filter = MemberFilter(search: '0002');
      final active = filter.withStatus(AppConstants.memberActive);
      expect(active.status, AppConstants.memberActive);
      expect(active.search, '0002');
    });
  });
}
