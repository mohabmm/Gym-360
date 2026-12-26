import 'package:flutter/material.dart';

import 'trainer_diet_strings.dart';

/// A short list to pick one of, from the bottom of the screen. Null when closed without a pick.
Future<T?> showDietChoice<T>(BuildContext context, {String? title, required List<(T, String)> choices}) => showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheet) => Directionality(
        textDirection: Localizations.localeOf(sheet).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (title != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(title, style: Theme.of(sheet).textTheme.titleLarge),
                ),
              for (final (value, text) in choices) ListTile(title: Text(text), onTap: () => Navigator.pop(sheet, value)),
            ]),
          ),
        ),
      ),
    );

/// The one day of [days] to change a meal on.
Future<int?> showDietDayChoice(BuildContext context, TrainerDietStrings s, Iterable<int> days) =>
    showDietChoice(context, title: s.whichDay, choices: [for (final d in days) (d, s.weekday(d))]);
