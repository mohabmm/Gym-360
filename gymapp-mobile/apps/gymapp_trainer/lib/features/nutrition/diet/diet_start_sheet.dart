import 'package:flutter/material.dart';

import 'trainer_diet_strings.dart';

enum DietStart { ready, written }

/// How the coach starts a client's diet: a ready one sized for them, or written meal by meal.
Future<DietStart?> showDietStartSheet(BuildContext context) => showModalBottomSheet<DietStart>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheet) {
        final s = TrainerDietStrings(Localizations.localeOf(sheet).languageCode == 'ar');
        Widget choice(DietStart start, IconData icon, String title, String hint) => ListTile(
              key: Key('diet-start-${start.name}'),
              leading: Icon(icon),
              title: Text(title),
              subtitle: Text(hint),
              onTap: () => Navigator.pop(sheet, start),
            );
        return Directionality(
          textDirection: s.isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(s.startTitle, style: Theme.of(sheet).textTheme.titleLarge),
                ),
                choice(DietStart.written, Icons.edit_note, s.startWritten, s.startWrittenHint),
                choice(DietStart.ready, Icons.restaurant_menu, s.startReady, s.startReadyHint),
              ]),
            ),
          ),
        );
      },
    );
