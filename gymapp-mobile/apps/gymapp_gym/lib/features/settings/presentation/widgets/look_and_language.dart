import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../../core/providers.dart';

/// The app's language and its light or dark look, kept on this phone. The coach and member apps had
/// both; the desk could not leave Arabic, or the look of the phone itself.
class LookAndLanguage extends ConsumerWidget {
  const LookAndLanguage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Choice<String>(
          title: isArabic ? 'اللغة' : 'Language',
          choices: const {'ar': 'العربية', 'en': 'English'},
          chosen: isArabic ? 'ar' : 'en',
          onChosen: (code) {
            ref.read(localeProvider.notifier).state = Locale(code);
            _keep(StorageKeys.locale, code);
          },
        ),
        const SizedBox(height: 16),
        _Choice<ThemeMode>(
          title: isArabic ? 'شكل الشاشة' : 'Appearance',
          choices: isArabic
              ? const {ThemeMode.light: 'فاتح', ThemeMode.dark: 'غامق', ThemeMode.system: 'زي الموبايل'}
              : const {ThemeMode.light: 'Light', ThemeMode.dark: 'Dark', ThemeMode.system: 'As phone'},
          chosen: ref.watch(themeModeProvider),
          onChosen: (mode) {
            ref.read(themeModeProvider.notifier).state = mode;
            _keep(StorageKeys.themeMode, mode.name);
          },
        ),
      ]),
    );
  }

  static void _keep(String key, String value) => unawaited(Hive.box<dynamic>(StorageKeys.settingsBox).put(key, value));
}

class _Choice<T> extends StatelessWidget {
  final String title;
  final Map<T, String> choices;
  final T chosen;
  final ValueChanged<T> onChosen;

  const _Choice({required this.title, required this.choices, required this.chosen, required this.onChosen});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final MapEntry(key: value, value: label) in choices.entries)
            ChoiceChip(label: Text(label), selected: value == chosen, onSelected: (_) => onChosen(value)),
        ]),
      ]);
}
