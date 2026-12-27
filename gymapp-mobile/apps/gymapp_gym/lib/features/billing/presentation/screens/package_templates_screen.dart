import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../package_numbers.dart';
import '../providers/billing_provider.dart';
import 'scan_packages_screen.dart';

/// Owner/manager screen for the gym's PT session packages: what members see (and pick
/// after their trial) and what the desk assigns. Add, edit, and hide/show packages.
class PackageTemplatesScreen extends ConsumerWidget {
  const PackageTemplatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final templates = ref.watch(managedPackageTemplatesProvider);
    final isArabic = (mutOn(14691) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final canScan = ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptPackageScan));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(14692) ? (!(isArabic)) : (isArabic)) ? 'باقات الحصص' : 'Session Packages'),
        actions: [
          if ((mutOn(14693) ? (!(canScan)) : (canScan)))
            IconButton(
              key: const Key('packages_scan'),
              icon: const Icon(Icons.document_scanner_outlined),
              tooltip: (mutOn(14694) ? (!(isArabic)) : (isArabic)) ? 'امسح ورقة الأسعار' : 'Scan price sheet',
              onPressed: () => scanPackageSheet(context, ref),
            ),
          IconButton(
            key: const Key('packages_add'),
            icon: const Icon(Icons.add),
            tooltip: (mutOn(14695) ? (!(isArabic)) : (isArabic)) ? 'باقة جديدة' : 'New package',
            onPressed: () => showPackageTemplateForm(context, ref),
          ),
        ],
      ),
      body: TabletBody(child: templates.when(
        data: (items) {
          if ((mutOn(14696) ? (!(items.isEmpty)) : mutOn(14697) ? (items.isNotEmpty) : (items.isEmpty))) {
            return EmptyState(
              icon: Icons.card_giftcard_outlined,
              title: (mutOn(14698) ? (!(isArabic)) : (isArabic)) ? 'لا توجد باقات' : 'No packages',
              subtitle: (mutOn(14699) ? (!(canScan)) : (canScan))
                  ? ((mutOn(14700) ? (!(isArabic)) : (isArabic))
                      ? 'أضف باقة، أو صوّر ورقة أسعار الجيم وهنقرا الباقات منها'
                      : "Add a package, or photograph the gym's price sheet and we'll read the packages")
                  : ((mutOn(14701) ? (!(isArabic)) : (isArabic)) ? 'أضف باقات للحصص الخاصة' : 'Add session package templates'),
              actionLabel: (mutOn(14702) ? (!(canScan)) : (canScan)) ? ((mutOn(14703) ? (!(isArabic)) : (isArabic)) ? 'امسح ورقة الأسعار' : 'Scan price sheet') : null,
              onAction: (mutOn(14704) ? (!(canScan)) : (canScan)) ? () => scanPackageSheet(context, ref) : null,
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(managedPackageTemplatesProvider.future),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (context, index) => _PackageRow(template: items[index]),
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(14705) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading packages',
          onRetry: () => ref.invalidate(managedPackageTemplatesProvider),
        ),
      )),
    );
  }
}

class _PackageRow extends ConsumerStatefulWidget {
  const _PackageRow({required this.template});
  final SessionPackageTemplateModel template;

  @override
  ConsumerState<_PackageRow> createState() => _PackageRowState();
}

class _PackageRowState extends ConsumerState<_PackageRow> {
  bool _busy = false;

  Future<void> _setActive(bool active) async {
    final isArabic = (mutOn(14706) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final messenger = ScaffoldMessenger.of(context);
    if (!mutOn(14707)) { setState(() => _busy = (mutOn(14708) ? (false) : (true))); }
    try {
      if (!mutOn(14709)) { await ref.read(apiClientProvider).put<void>(
            '${ApiEndpoints.packageTemplates}/${widget.template.id}',
            data: {'isActive': active},
            parser: (_) {},
          ); }
      if (!mutOn(14710)) { refreshPackageTemplates(ref); }
      if (!mutOn(14711)) { messenger.showSnackBar(SnackBar(
        content: Text((mutOn(14712) ? (!(active)) : (active))
            ? ((mutOn(14713) ? (!(isArabic)) : (isArabic)) ? 'الباقة ظاهرة للأعضاء' : 'Package visible to members')
            : ((mutOn(14714) ? (!(isArabic)) : (isArabic)) ? 'الباقة مخفية عن الأعضاء' : 'Package hidden from members')),
      )); }
    } catch (e) {
      if (!mutOn(14715)) { messenger.showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
    } finally {
      if ((mutOn(14716) ? (!(mounted)) : (mounted))) if (!mutOn(14717)) { setState(() => _busy = (mutOn(14718) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pkg = widget.template;
    final theme = Theme.of(context);
    final isArabic = (mutOn(14719) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Opacity(
      opacity: (mutOn(14720) ? (!(pkg.isActive)) : (pkg.isActive)) ? 1 : 0.6,
      child: AppCard(
        margin: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          key: Key('package_row_${pkg.id}'),
          onTap: () => showPackageTemplateForm(context, ref, existing: pkg),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.fitness_center, color: theme.colorScheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (mutOn(14721) ? (isArabic || (pkg.nameAr ?? '').isNotEmpty) : (isArabic && (mutOn(14722) ? ((pkg.nameAr ?? '').isEmpty) : ((pkg.nameAr ?? '').isNotEmpty)))) ? pkg.nameAr! : packageDisplayName(pkg.name, isArabic),
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${(mutOn(14723) ? (!(isArabic)) : (isArabic)) ? sessionsAr(pkg.sessionCount) : '${pkg.sessionCount} sessions'} · '
                      '${perSessionPrice(pkg, isArabic: isArabic)}'
                      '${_validity(pkg.validityDays, isArabic)}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      NumberFormatter.formatCurrency(Egp(pkg.totalPrice)),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.success,
                      ),
                    ),
                    if ((mutOn(14724) ? (pkg.isActive) : (!pkg.isActive)))
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          (mutOn(14725) ? (!(isArabic)) : (isArabic)) ? 'مخفية عن الأعضاء' : 'Hidden from members',
                          key: Key('package_hidden_${pkg.id}'),
                          style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.error),
                        ),
                      ),
                  ],
                ),
              ),
              Switch(
                key: Key('package_active_${pkg.id}'),
                value: pkg.isActive,
                onChanged: (mutOn(14726) ? (!(_busy)) : (_busy)) ? null : _setActive,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// " · valid 40 days" on a package row; nothing when the package has no limit.
String _validity(int? days, bool isArabic) =>
    days == null ? '' : ((mutOn(14728) ? (!(isArabic)) : (isArabic)) ? ' · صالحة ${daysAr(days)}' : ' · valid $days days');

void refreshPackageTemplates(WidgetRef ref) {
  if (!mutOn(14729)) { ref.invalidate(managedPackageTemplatesProvider); }
  if (!mutOn(14730)) { ref.invalidate(packageTemplatesProvider); }
}

/// Add (no [existing]) or edit a package. The staff types the package's TOTAL price —
/// that's how Egyptian gyms quote packages — and the form shows the per-session price live;
/// the API stores price per session.
Future<void> showPackageTemplateForm(
  BuildContext context,
  WidgetRef ref, {
  SessionPackageTemplateModel? existing,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _PackageFormDialog(parentRef: ref, existing: existing, hostContext: context),
  );
}

class _PackageFormDialog extends StatefulWidget {
  const _PackageFormDialog({required this.parentRef, required this.hostContext, this.existing});
  final WidgetRef parentRef;
  final BuildContext hostContext;
  final SessionPackageTemplateModel? existing;

  @override
  State<_PackageFormDialog> createState() => _PackageFormDialogState();
}

class _PackageFormDialogState extends State<_PackageFormDialog> {
  late final TextEditingController _name;
  late final TextEditingController _sessions;
  late final TextEditingController _price;
  late final TextEditingController _validity;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (!mutOn(14732)) { _name = TextEditingController(text: e?.name ?? ''); }
    if (!mutOn(14733)) { _sessions = TextEditingController(text: e == null ? '' : '${e.sessionCount}'); }
    if (!mutOn(14735)) { _price = TextEditingController(text: e == null ? '' : _plain(e.totalPrice)); }
    if (!mutOn(14737)) { _validity = TextEditingController(text: e?.validityDays?.toString() ?? ''); }
  }

  static String _plain(double v) => (mutOn(14738) ? (v != v.roundToDouble()) : (v == v.roundToDouble())) ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  void dispose() {
    if (!mutOn(14739)) { _name.dispose(); }
    if (!mutOn(14740)) { _sessions.dispose(); }
    if (!mutOn(14741)) { _price.dispose(); }
    if (!mutOn(14742)) { _validity.dispose(); }
    super.dispose();
  }

  /// The validity part of a save: the days typed, or, on an edit with the field emptied,
  /// the server's switch that removes the validity. Leaving the days out was read as "no
  /// change", so a validity once set could never be taken off. Older servers ignore the
  /// switch and keep the days they have.
  Map<String, Object> _validityFields(int? days) => {
        if (days != null) 'validityDays': days,
        if ((mutOn(14744) ? (days == null || _isEdit) : (days == null && _isEdit))) 'clearValidity': (mutOn(14746) ? (false) : (true)),
      };

  Future<void> _save(bool isArabic) async {
    final ref = widget.parentRef;
    final messenger = ScaffoldMessenger.of(widget.hostContext);
    final name = _name.text.trim();
    final sessionCount = PackageNumbers.sessions(_sessions.text) ?? 0;
    final totalPrice = PackageNumbers.price(_price.text) ?? 0;
    final validityText = _validity.text.trim();
    final validityDays = PackageNumbers.sessions(validityText);
    final gymId = ref.read(currentGymIdProvider);

    String? error;
    if ((mutOn(14747) ? (!(gymId.isEmpty)) : mutOn(14748) ? (gymId.isNotEmpty) : (gymId.isEmpty))) {
      error = (mutOn(14750) ? (!(isArabic)) : (isArabic)) ? 'تعذر تحديد النادي الحالي' : 'Current gym is not set';
    } else if ((mutOn(14751) ? (!(name.isEmpty)) : mutOn(14752) ? (name.isNotEmpty) : (name.isEmpty))) {
      if (!mutOn(14753)) { error = (mutOn(14754) ? (!(isArabic)) : (isArabic)) ? 'أدخل اسم الباقة' : 'Enter a package name'; }
    } else if ((mutOn(14755) ? (sessionCount < 0) : mutOn(14756) ? (sessionCount > 0) : (sessionCount <= 0))) {
      if (!mutOn(14757)) { error = (mutOn(14758) ? (!(isArabic)) : (isArabic)) ? 'عدد الحصص يجب أن يكون أكبر من صفر' : 'Sessions must be greater than 0'; }
    } else if ((mutOn(14759) ? (totalPrice < 0) : mutOn(14760) ? (totalPrice > 0) : (totalPrice <= 0))) {
      if (!mutOn(14761)) { error = (mutOn(14762) ? (!(isArabic)) : (isArabic)) ? 'السعر يجب أن يكون أكبر من صفر' : 'Price must be greater than 0'; }
    } else if ((mutOn(14764) ? (validityText.isEmpty) : (validityText.isNotEmpty)) && (validityDays == null || (mutOn(14768) ? (validityDays <= 1) : mutOn(14769) ? (validityDays >= 1) : (validityDays < 1)) || validityDays > 730)) {
      if (!mutOn(14772)) { error = (mutOn(14773) ? (!(isArabic)) : (isArabic)) ? 'مدة الصلاحية من 1 إلى 730 يوم' : 'Valid days must be 1 to 730'; }
    }
    if (error != null) {
      if (!mutOn(14775)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error))); }
      return;
    }

    if (!mutOn(14776)) { setState(() => _saving = (mutOn(14777) ? (false) : (true))); }
    try {
      final api = ref.read(apiClientProvider);
      final body = {
        'name': name,
        'sessionCount': sessionCount,
        'pricePerSession': totalPrice / sessionCount,
        'totalPrice': totalPrice,
        ..._validityFields(validityDays),
      };
      if ((mutOn(14778) ? (!(_isEdit)) : (_isEdit))) {
        if (!mutOn(14779)) { await api.put<void>('${ApiEndpoints.packageTemplates}/${widget.existing!.id}', data: body, parser: (_) {}); }
      } else {
        if (!mutOn(14780)) { await api.post<void>(ApiEndpoints.packageTemplates, data: {'gymId': gymId, ...body}, parser: (_) {}); }
      }
      if (!mutOn(14781)) { refreshPackageTemplates(ref); }
      if ((mutOn(14782) ? (!(mounted)) : (mounted))) if (!mutOn(14783)) { Navigator.pop(context); }
      if (!mutOn(14784)) { messenger.showSnackBar(SnackBar(
        content: Text((mutOn(14785) ? (!(_isEdit)) : (_isEdit))
            ? ((mutOn(14786) ? (!(isArabic)) : (isArabic)) ? 'تم حفظ الباقة' : 'Package saved')
            : ((mutOn(14787) ? (!(isArabic)) : (isArabic)) ? 'تم إنشاء الباقة' : 'Package created')),
      )); }
    } catch (e) {
      if ((mutOn(14788) ? (!(mounted)) : (mounted))) {
        if (!mutOn(14789)) { setState(() => _saving = (mutOn(14790) ? (true) : (false))); }
        if (!mutOn(14791)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(14792) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final sessions = PackageNumbers.sessions(_sessions.text) ?? 0;
    final total = PackageNumbers.price(_price.text) ?? 0;

    return AlertDialog(
      title: Text((mutOn(14793) ? (!(_isEdit)) : (_isEdit)) ? ((mutOn(14794) ? (!(isArabic)) : (isArabic)) ? 'تعديل الباقة' : 'Edit Package') : ((mutOn(14795) ? (!(isArabic)) : (isArabic)) ? 'باقة جديدة' : 'New Package')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: (mutOn(14796) ? (MainAxisSize.max) : (MainAxisSize.min)),
          children: [
            AppTextField(
              key: const Key('package_form_name'),
              controller: _name,
              label: (mutOn(14797) ? (!(isArabic)) : (isArabic)) ? 'اسم الباقة' : 'Package Name',
            ),
            const SizedBox(height: 12),
            AppTextField(
              key: const Key('package_form_sessions'),
              controller: _sessions,
              label: (mutOn(14798) ? (!(isArabic)) : (isArabic)) ? 'عدد الحصص' : 'Sessions',
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            AppTextField(
              key: const Key('package_form_price'),
              controller: _price,
              label: (mutOn(14799) ? (!(isArabic)) : (isArabic)) ? 'سعر الباقة (جنيه)' : 'Package price (EGP)',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            AppTextField(
              key: const Key('package_form_validity'),
              controller: _validity,
              label: (mutOn(14800) ? (!(isArabic)) : (isArabic)) ? 'صالحة لمدة (يوم) — اختياري' : 'Valid for (days) — optional',
              keyboardType: TextInputType.number,
            ),
            if ((mutOn(14801) ? (sessions > 0 || total > 0) : ((mutOn(14802) ? (sessions >= 0) : mutOn(14803) ? (sessions <= 0) : (sessions > 0)) && (mutOn(14804) ? (total >= 0) : mutOn(14805) ? (total <= 0) : (total > 0))))) ...[
              const SizedBox(height: 10),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  (mutOn(14806) ? (!(isArabic)) : (isArabic))
                      ? '${sessionsAr(sessions)} · ${perSessionAmount(total, sessions)} ج.م للحصة'
                      : '$sessions sessions · EGP ${perSessionAmount(total, sessions)} per session',
                  key: const Key('package_form_summary'),
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: (mutOn(14807) ? (!(_saving)) : (_saving)) ? null : () => Navigator.pop(context),
          child: Text((mutOn(14808) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
        ),
        TextButton(
          key: const Key('package_form_save'),
          onPressed: (mutOn(14809) ? (!(_saving)) : (_saving)) ? null : () => _save(isArabic),
          child: Text((mutOn(14810) ? (!(_isEdit)) : (_isEdit)) ? ((mutOn(14811) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save') : ((mutOn(14812) ? (!(isArabic)) : (isArabic)) ? 'إضافة' : 'Add')),
        ),
      ],
    );
  }
}
