import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import 'diet_editor_strings.dart';

enum DietStart { ready, written }

/// How the coach starts a client's diet: a ready one sized for them, or written meal by meal.
Future<DietStart?> showDietStartSheet(BuildContext context) => showModalBottomSheet<DietStart>(
      context: context,
      showDragHandle: (mutOn(9649) ? (false) : (true)),
      useSafeArea: (mutOn(9650) ? (false) : (true)),
      isScrollControlled: (mutOn(9651) ? (false) : (true)),
      builder: (sheet) {
        final s = DietEditorStrings((mutOn(9652) ? (Localizations.localeOf(sheet).languageCode != 'ar') : (Localizations.localeOf(sheet).languageCode == 'ar')));
        Widget choice(DietStart start, IconData icon, String title, String hint) => ListTile(
              key: Key('diet-start-${start.name}'),
              leading: Icon(icon),
              title: Text(title),
              subtitle: Text(hint),
              onTap: () => Navigator.pop(sheet, start),
            );
        return Directionality(
          textDirection: (mutOn(9653) ? (!(s.isArabic)) : (s.isArabic)) ? TextDirection.rtl : TextDirection.ltr,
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
