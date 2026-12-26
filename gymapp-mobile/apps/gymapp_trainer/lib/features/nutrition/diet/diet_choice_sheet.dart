import 'package:flutter/material.dart';

/// A short list to pick one of, from the bottom of the screen. Null when closed without a pick.
Future<T?> showDietChoice<T>(BuildContext context, {required List<(T, String)> choices}) => showModalBottomSheet<T>(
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
              for (final (value, text) in choices) ListTile(title: Text(text), onTap: () => Navigator.pop(sheet, value)),
            ]),
          ),
        ),
      ),
    );
