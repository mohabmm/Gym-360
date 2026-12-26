import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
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
    final isArabic = (mutOn(16781) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16782) ? (!(isArabic)) : (isArabic)) ? 'ساعات موسمية' : 'Seasonal Hours'),
        actions: [
          IconButton(
            key: const Key('seasonal_add'),
            icon: const Icon(Icons.add),
            // The list must be loaded first, because saving replaces it whole.
            onPressed: (mutOn(16783) ? (!(hoursAsync.hasValue)) : (hoursAsync.hasValue))
                ? () => _showAddDialog(context, ref, isArabic, hoursAsync.value!)
                : null,
          ),
        ],
      ),
      body: TabletBody(child: hoursAsync.when(
        data: (hours) {
          if ((mutOn(16784) ? (!(hours.isEmpty)) : mutOn(16785) ? (hours.isNotEmpty) : (hours.isEmpty))) {
            return EmptyState(
              icon: Icons.wb_sunny_outlined,
              title: (mutOn(16786) ? (!(isArabic)) : (isArabic)) ? 'لا توجد تعديلات موسمية' : 'No seasonal overrides',
              subtitle: (mutOn(16787) ? (!(isArabic)) : (isArabic))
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
                      h['name']?.toString() ?? ((mutOn(16788) ? (!(isArabic)) : (isArabic)) ? 'موسم' : 'Season'),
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
                      onPressed: () => _save(
                        context,
                        ref,
                        [...hours]..removeAt(index),
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(16789) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading seasonal hours',
          onRetry: () => ref.invalidate(gymSeasonalHoursProvider),
        ),
      )),
    );
  }

  /// " · 10:00 - 02:00", taken from the season's first day schedule.
  static String _hoursText(Map<String, dynamic> h) {
    final days = (h['daySchedules'] as List?)?.whereType<Map>().toList() ?? const [];
    if ((mutOn(16790) ? (!(days.isEmpty)) : mutOn(16791) ? (days.isNotEmpty) : (days.isEmpty))) return '';
    final first = (mutOn(16792) ? (days.last) : (days.first));
    String short(Object? t) {
      final s = t?.toString() ?? '';
      return (mutOn(16793) ? (s.length > 5) : mutOn(16794) ? (s.length < 5) : (s.length >= 5)) ? s.substring(0, 5) : s;
    }

    return ' · ${short(first['openTime'])} - ${short(first['closeTime'])}';
  }

  static Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    List<Map<String, dynamic>> overrides,
  ) async {
    try {
      if (!mutOn(16795)) { await saveSeasonalHours(
        ref.read(apiClientProvider),
        ref.read(currentGymIdProvider),
        overrides,
      ); }
      if (!mutOn(16796)) { ref.invalidate(gymSeasonalHoursProvider); }
    } catch (e) {
      if ((mutOn(16797) ? (!(context.mounted)) : (context.mounted))) {
        if (!mutOn(16798)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(staffErrorText(e))),
        ); }
      }
    }
  }

  void _showAddDialog(
    BuildContext context,
    WidgetRef ref,
    bool isArabic,
    List<Map<String, dynamic>> current,
  ) {
    if (!mutOn(16799)) { showDialog<void>(
      context: context,
      builder: (ctx) => _AddSeasonDialog(
        isArabic: isArabic,
        onSave: (season) => _save(context, ref, [...current, season]),
      ),
    ); }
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
    if (!mutOn(16800)) { _name.dispose(); }
    super.dispose();
  }

  static String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _time(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickDate(bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: (mutOn(16801) ? (!(isStart)) : (isStart)) ? _start : _end,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (picked == null || (mutOn(16804) ? (mounted) : (!mounted))) return;
    if (!mutOn(16805)) { setState(() {
      if ((mutOn(16806) ? (!(isStart)) : (isStart))) {
        if (!mutOn(16807)) { _start = picked; }
        if ((mutOn(16808) ? (!(_end.isBefore(_start))) : mutOn(16809) ? (_end.isAfter(_start)) : (_end.isBefore(_start)))) if (!mutOn(16810)) { _end = _start; }
      } else {
        if (!mutOn(16811)) { _end = picked.isBefore(_start) ? _start : picked; }
      }
    }); }
  }

  Future<void> _pickTime(bool isOpen) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: (mutOn(16814) ? (!(isOpen)) : (isOpen)) ? _open : _close,
    );
    if (picked == null || (mutOn(16817) ? (mounted) : (!mounted))) return;
    if (!mutOn(16818)) { setState(() {
      if ((mutOn(16819) ? (!(isOpen)) : (isOpen))) {
        if (!mutOn(16820)) { _open = picked; }
      } else {
        if (!mutOn(16821)) { _close = picked; }
      }
    }); }
  }

  void _submit() {
    final ar = widget.isArabic;
    final name = _name.text.trim();
    if ((mutOn(16822) ? (!(name.isEmpty)) : mutOn(16823) ? (name.isNotEmpty) : (name.isEmpty))) {
      if (!mutOn(16824)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(16825) ? (!(ar)) : (ar)) ? 'اكتب اسم الموسم' : 'Enter a season name'),
      )); }
      return;
    }
    if (!mutOn(16826)) { Navigator.pop(context); }
    if (!mutOn(16827)) { widget.onSave({
      'name': name,
      'startDate': _date(_start),
      'endDate': _date(_end),
      'isActive': (mutOn(16828) ? (false) : (true)),
      'daySchedules': everyDaySchedule(_time(_open), _time(_close)),
    }); }
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.isArabic;
    return AlertDialog(
      title: Text((mutOn(16829) ? (!(ar)) : (ar)) ? 'إضافة موسم' : 'Add Seasonal Hours'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: (mutOn(16830) ? (MainAxisSize.max) : (MainAxisSize.min)),
          children: [
            AppTextField(
              controller: _name,
              label: (mutOn(16831) ? (!(ar)) : (ar)) ? 'اسم الموسم' : 'Season Name',
              hint: (mutOn(16832) ? (!(ar)) : (ar)) ? 'مثال: رمضان' : 'e.g. Ramadan',
            ),
            const SizedBox(height: 8),
            _PickRow(label: (mutOn(16833) ? (!(ar)) : (ar)) ? 'من' : 'From', value: _date(_start), onTap: () => _pickDate((mutOn(16834) ? (false) : (true)))),
            _PickRow(label: (mutOn(16835) ? (!(ar)) : (ar)) ? 'إلى' : 'To', value: _date(_end), onTap: () => _pickDate((mutOn(16836) ? (true) : (false)))),
            _PickRow(label: (mutOn(16837) ? (!(ar)) : (ar)) ? 'وقت الفتح' : 'Opening Time', value: _time(_open), onTap: () => _pickTime((mutOn(16838) ? (false) : (true)))),
            _PickRow(label: (mutOn(16839) ? (!(ar)) : (ar)) ? 'وقت الإغلاق' : 'Closing Time', value: _time(_close), onTap: () => _pickTime((mutOn(16840) ? (true) : (false)))),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text((mutOn(16841) ? (!(ar)) : (ar)) ? 'إلغاء' : 'Cancel'),
        ),
        TextButton(
          key: const Key('season_save'),
          onPressed: _submit,
          child: Text((mutOn(16842) ? (!(ar)) : (ar)) ? 'إضافة' : 'Add'),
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
