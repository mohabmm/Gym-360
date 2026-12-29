import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'friendly_error.dart';
import 'providers.dart';

/// Part of a page that did not load. For someone the gym took off its list nothing of the gym loads,
/// and trying again never helps: they are told that instead, in the words of the home page.
class LoadFailed extends ConsumerWidget {
  final String message;
  final String? messageAr;
  final VoidCallback? onRetry;
  final String? retryLabel;
  final bool compact;

  const LoadFailed({super.key, required this.message, this.messageAr, this.onRetry, this.retryLabel, this.compact = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final left = ref.watch(authProvider).valueOrNull?.user?.hasLeftTheGym ?? false;
    if (!left) return AppErrorWidget(message: message, messageAr: messageAr, onRetry: onRetry, retryLabel: retryLabel, compact: compact);
    return AppErrorWidget(
      message: notInTheGym(isArabic: false),
      messageAr: notInTheGym(isArabic: true),
      icon: Icons.storefront_outlined,
      compact: compact,
    );
  }
}
