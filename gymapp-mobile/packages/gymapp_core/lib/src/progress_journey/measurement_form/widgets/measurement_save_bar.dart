import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../measurement_form_strings.dart';

/// Sticky bottom bar: how many values are filled, why Save is off, and the Save button.
class MeasurementSaveBar extends StatelessWidget {
  final MeasurementFormStrings strings;
  final int filled;

  /// Shown instead of the count while Save is disabled (null = can save).
  final String? blockedReason;
  final bool saving;

  /// Why the last try was not saved, above the button that tries again: a bar at the foot of the
  /// page sat on it.
  final String? problem;
  final VoidCallback onSave;

  const MeasurementSaveBar({
    super.key,
    required this.strings,
    required this.filled,
    required this.blockedReason,
    required this.saving,
    required this.onSave,
    this.problem,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      elevation: 8,
      color: theme.colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (problem case final problem?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(problem, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error)),
                ),
              Row(children: [Expanded(child: _count(theme)), const SizedBox(width: 12), _saveButton()]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _count(ThemeData theme) => Text(
        blockedReason ?? strings.filled(filled),
        style: theme.textTheme.bodySmall?.copyWith(
          color: blockedReason == null ? AppColors.grey500 : AppColors.error,
          fontWeight: FontWeight.w600,
        ),
      );

  Widget _saveButton() => FilledButton.icon(
        key: const ValueKey('save-measurements'),
        onPressed: saving || blockedReason != null ? null : onSave,
        icon: saving
            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.check),
        label: Text(strings.saveCount(filled)),
      );
}
