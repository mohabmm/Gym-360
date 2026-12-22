import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/features/announcements/presentation/providers/announcements_provider.dart';
import 'package:gymapp_gym/features/announcements/presentation/screens/announcement_list_screen.dart';

class _Auth extends AuthNotifier {
  final String role;
  _Auth(this.role);

  @override
  Future<AuthState> build() async => AuthState(status: AuthStatus.authenticated, staffRole: role);
}

/// A receptionist saw the "+" and only learned from a 403 that they may not post.
Future<void> _pump(WidgetTester tester, String role) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      authProvider.overrideWith(() => _Auth(role)),
      announcementsProvider.overrideWith((ref) async => const []),
    ],
    child: const MaterialApp(home: AnnouncementListScreen()),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a receptionist reads announcements but gets no "+" button', (tester) async {
    await _pump(tester, 'receptionist');

    expect(find.text('No announcements'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Create a new announcement to get started'), findsNothing);
  });

  testWidgets('managers and owners keep the "+" button', (tester) async {
    for (final role in ['manager', 'owner']) {
      await _pump(tester, role);
      expect(find.byType(FloatingActionButton), findsOneWidget, reason: role);
    }
  });
}
