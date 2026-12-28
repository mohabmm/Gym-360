import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'providers.dart';
import 'staff_passwords.dart';

/// Put around the whole app in `main()`: whoever signs in with a password others know chooses
/// their own before any screen of it.
class FirstPasswordGate extends ConsumerWidget {
  final Widget child;

  const FirstPasswordGate({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider).valueOrNull;
    final person = auth?.status == AuthStatus.authenticated ? auth?.user : null;
    final account = ref.read(authProvider.notifier);
    return NewPasswordGate(
      person: person,
      save: account.chooseOwnPassword,
      signOut: account.logout,
      helper: passwordHelperOf(auth?.staffRole),
      child: child,
    );
  }
}
