import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The password just typed on the sign-in form, so the "choose a new password" screen right after
/// it does not ask for it again. In memory only: never saved, and forgotten as soon as that screen
/// is done or was not needed.
class TypedPassword {
  final String text;

  const TypedPassword(this.text);

  /// Never the password itself: this text can reach a log.
  @override
  String toString() => 'TypedPassword';
}

final typedPasswordProvider = StateProvider<TypedPassword?>((_) => null);

/// Signs in with [password] kept for the screen after it; forgotten if the sign-in fails.
Future<void> signInKeepingPassword(WidgetRef ref, String password, Future<void> Function() signIn) async {
  final typed = ref.read(typedPasswordProvider.notifier);
  typed.state = TypedPassword(password);
  try {
    await signIn();
  } catch (_) {
    typed.state = null;
    rethrow;
  }
}
