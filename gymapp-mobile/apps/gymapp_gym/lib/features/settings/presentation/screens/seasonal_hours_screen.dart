import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../providers/settings_provider.dart';
import '../../../../core/error_text.dart';

class SeasonalHoursScreen extends ConsumerWidget {
  const SeasonalHoursScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hoursAsync = ref.watch(gymSeasonalHoursProvider);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final theme = Theme.of(context);
    final saving = ref.watch(savingWholeListProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'ساعات موسمية' : 'Seasonal Hours'),
        actions: [
          IconButton(
            key: const Key('seasonal_add'),
            icon: const Icon(Icons.add),
            // The list must be loaded first, because saving replaces it whole.
            onPressed: hoursAsync.hasValue && !saving
                ? () => _showAddDialog(context, ref, isArabic, hoursAsync.value!)
                : null,
          ),
        ],
      ),
      body: TabletBody(child: hoursAsync.when(
        data: (hours) {
          if (hours.isEmpty) {
            return EmptyState(
              icon: Icons.wb_sunny_outlined,
              title: isArabic ? 'لا توجد تعديلات موسمية' : 'No seasonal overrides',
              subtitle: isArabic
                  ? 'أضف مواعيد خاصة لرمضان وغيره'
                  : 'Add special hours for Ramadan and other seasons',
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(gymSeasonalHoursProvider.future),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: hours.length,
              itemBuilder: (context, index) {
                final h = hours[index];
                return AppCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.wb_sunny_outlined),
                    title: Text(
                      h['name']?.toString() ?? (isArabic ? 'موسم' : 'Season'),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      '${h['startDate'] ?? ''} - ${h['endDate'] ?? ''}${_hoursText(h)}',
                      style: theme.textTheme.bodySmall,
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: AppColors.error),
                      onPressed: saving
                          ? null
                          : () => _save(context, ref, [...hours]..removeAt(index)),
                    ),
                  ),
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: isArabic ? 'خطأ في التحميل' : 'Error loading seasonal hours',
          onRetry: () => ref.invalidate(gymSeasonalHoursProvider),
        ),
      )),
    );
  }

  /// " · 10:00 - 02:00", taken from the season's first day schedule.
  static String _hoursText(Map<String, dynamic> h) {
    final days = (h['daySchedules'] as List?)?.whereType<Map>().toList() ?? const [];
    if (days.isEmpty) return '';
    final first = days.first;
    String short(Object? t) {
      final s = t?.toString() ?? '';
      return s.length >= 5 ? s.substring(0, 5) : s;
    }

    return ' · ${short(first['openTime'])} - ${short(first['closeTime'])}';
  }

  static Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    List<Map<String, dynamic>> overrides,
  ) async {
    final api = ref.read(apiClientProvider);
    final gymId = ref.read(currentGymIdProvider);
    try {
      await saveWholeList(
        ProviderScope.containerOf(context, listen: false),
        gymSeasonalHoursProvider,
        () => saveSeasonalHours(api, gymId, overrides),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(staffErrorText(e))),
        );
      }
    }
  }

  void _showAddDialog(
    BuildContext context,
    WidgetRef ref,
    bool isArabic,
    List<Map<String, dynamic>> current,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => _AddSeasonDialog(
        isArabic: isArabic,
        onSave: (season) => _save(context, ref, [...current, season]),
      ),
    );
  }
}

class _AddSeasonDialog extends StatefulWidget {
  final bool isArabic;
  final Future<void> Function(Map<String, dynamic> season) onSave;

  const _AddSeasonDialog({required this.isArabic, required this.onSave});

  @override
  State<_AddSeasonDialog> createState() => _AddSeasonDialogState();
}

class _AddSeasonDialogState extends State<_AddSeasonDialog> {
  final _name = TextEditingController();
  DateTime _start = DateTime.now();
  DateTime _end = DateTime.now().add(const Duration(days: 30));
  TimeOfDay _open = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _close = const TimeOfDay(hour: 22, minute: 0);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  static String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _time(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickDate(bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _start : _end,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _start = picked;
        if (_end.isBefore(_start)) _end = _start;
      } else {
        _end = picked.isBefore(_start) ? _start : picked;
      }
    });
  }

  Future<void> _pickTime(bool isOpen) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isOpen ? _open : _close,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isOpen) {
        _open = picked;
      } else {
        _close = picked;
      }
    });
  }

  void _submit() {
    final ar = widget.isArabic;
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ar ? 'اكتب اسم الموسم' : 'Enter a season name'),
      ));
      return;
    }
    Navigator.pop(context);
    widget.onSave({
      'name': name,
      'startDate': _date(_start),
      'endDate': _date(_end),
      'isActive': true,
      'daySchedules': everyDaySchedule(_time(_open), _time(_close)),
    });
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.isArabic;
    return AlertDialog(
      title: Text(ar ? 'إضافة موسم' : 'Add Seasonal Hours'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(
              controller: _name,
              label: ar ? 'اسم الموسم' : 'Season Name',
              hint: ar ? 'مثال: رمضان' : 'e.g. Ramadan',
            ),
            const SizedBox(height: 8),
            _PickRow(label: ar ? 'من' : 'From', value: _date(_start), onTap: () => _pickDate(true)),
            _PickRow(label: ar ? 'إلى' : 'To', value: _date(_end), onTap: () => _pickDate(false)),
            _PickRow(label: ar ? 'وقت الفتح' : 'Opening Time', value: _time(_open), onTap: () => _pickTime(true)),
            _PickRow(label: ar ? 'وقت الإغلاق' : 'Closing Time', value: _time(_close), onTap: () => _pickTime(false)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(ar ? 'إلغاء' : 'Cancel'),
        ),
        TextButton(
          key: const Key('season_save'),
          onPressed: _submit,
          child: Text(ar ? 'إضافة' : 'Add'),
        ),
      ],
    );
  }
}

class _PickRow extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;

  const _PickRow({required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(label),
        trailing: Text(value),
        onTap: onTap,
      );
}
