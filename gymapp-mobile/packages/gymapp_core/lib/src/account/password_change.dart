import 'package:equatable/equatable.dart';

/// What a person types to change their own password.
class PasswordChange extends Equatable {
  /// The one they sign in with now.
  final String current;

  /// The one they want.
  final String next;

  const PasswordChange({required this.current, required this.next});

  @override
  List<Object?> get props => [current, next];

  /// Never the passwords themselves: this text can reach a log.
  @override
  String toString() => 'PasswordChange';
}
