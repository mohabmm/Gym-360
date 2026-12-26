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
    final isArabic = (mutOn(14610) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final canScan = ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptPackageScan));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(14611) ? (!(isArabic)) : (isArabic)) ? 'باقات الحصص' : 'Session Packages'),
        actions: [
          if ((mutOn(14612) ? (!(canScan)) : (canScan)))
            IconButton(
              key: const Key('packages_scan'),
              icon: const Icon(Icons.document_scanner_outlined),
              tooltip: (mutOn(14613) ? (!(isArabic)) : (isArabic)) ? 'امسح ورقة الأسعار' : 'Scan price sheet',
              onPressed: () => scanPackageSheet(context, ref),
            ),
          IconButton(
            key: const Key('packages_add'),
            icon: const Icon(Icons.add),
            tooltip: (mutOn(14614) ? (!(isArabic)) : (isArabic)) ? 'باقة جديدة' : 'New package',
            onPressed: () => showPackageTemplateForm(context, ref),
          ),
        ],
      ),
      body: TabletBody(child: templates.when(
        data: (items) {
          if ((mutOn(14615) ? (!(items.isEmpty)) : mutOn(14616) ? (items.isNotEmpty) : (items.isEmpty))) {
            return EmptyState(
              icon: Icons.card_giftcard_outlined,
              title: (mutOn(14617) ? (!(isArabic)) : (isArabic)) ? 'لا توجد باقات' : 'No packages',
              subtitle: (mutOn(14618) ? (!(canScan)) : (canScan))
                  ? ((mutOn(14619) ? (!(isArabic)) : (isArabic))
                      ? 'أضف باقة، أو صوّر ورقة أسعار الجيم وهنقرا الباقات منها'
                      : "Add a package, or photograph the gym's price sheet and we'll read the packages")
                  : ((mutOn(14620) ? (!(isArabic)) : (isArabic)) ? 'أضف باقات للحصص الخاصة' : 'Add session package templates'),
              actionLabel: (mutOn(14621) ? (!(canScan)) : (canScan)) ? ((mutOn(14622) ? (!(isArabic)) : (isArabic)) ? 'امسح ورقة الأسعار' : 'Scan price sheet') : null,
              onAction: (mutOn(14623) ? (!(canScan)) : (canScan)) ? () => scanPackageSheet(context, ref) : null,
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
          message: (mutOn(14624) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading packages',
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
    final isArabic = (mutOn(14625) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final messenger = ScaffoldMessenger.of(context);
    if (!mutOn(14626)) { setState(() => _busy = (mutOn(14627) ? (false) : (true))); }
    try {
      if (!mutOn(14628)) { await ref.read(apiClientProvider).put<void>(
            '${ApiEndpoints.packageTemplates}/${widget.template.id}',
            data: {'isActive': active},
            parser: (_) {},
          ); }
      if (!mutOn(14629)) { refreshPackageTemplates(ref); }
      if (!mutOn(14630)) { messenger.showSnackBar(SnackBar(
        content: Text((mutOn(14631) ? (!(active)) : (active))
            ? ((mutOn(14632) ? (!(isArabic)) : (isArabic)) ? 'الباقة ظاهرة للأعضاء' : 'Package visible to members')
            : ((mutOn(14633) ? (!(isArabic)) : (isArabic)) ? 'الباقة مخفية عن الأعضاء' : 'Package hidden from members')),
      )); }
    } catch (e) {
      if (!mutOn(14634)) { messenger.showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
    } finally {
      if ((mutOn(14635) ? (!(mounted)) : (mounted))) if (!mutOn(14636)) { setState(() => _busy = (mutOn(14637) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pkg = widget.template;
    final theme = Theme.of(context);
    final isArabic = (mutOn(14638) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Opacity(
      opacity: (mutOn(14639) ? (!(pkg.isActive)) : (pkg.isActive)) ? 1 : 0.6,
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
                      (mutOn(14640) ? (isArabic || (pkg.nameAr ?? '').isNotEmpty) : (isArabic && (mutOn(14641) ? ((pkg.nameAr ?? '').isEmpty) : ((pkg.nameAr ?? '').isNotEmpty)))) ? pkg.nameAr! : packageDisplayName(pkg.name, isArabic),
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${(mutOn(14642) ? (!(isArabic)) : (isArabic)) ? sessionsAr(pkg.sessionCount) : '${pkg.sessionCount} sessions'} · '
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
                    if ((mutOn(14643) ? (pkg.isActive) : (!pkg.isActive)))
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          (mutOn(14644) ? (!(isArabic)) : (isArabic)) ? 'مخفية عن الأعضاء' : 'Hidden from members',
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
                onChanged: (mutOn(14645) ? (!(_busy)) : (_busy)) ? null : _setActive,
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
    days == null ? '' : ((mutOn(14647) ? (!(isArabic)) : (isArabic)) ? ' · صالحة ${daysAr(days)}' : ' · valid $days days');

void refreshPackageTemplates(WidgetRef ref) {
  if (!mutOn(14648)) { ref.invalidate(managedPackageTemplatesProvider); }
  if (!mutOn(14649)) { ref.invalidate(packageTemplatesProvider); }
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
    if (!mutOn(14651)) { _name = TextEditingController(text: e?.name ?? ''); }
    if (!mutOn(14652)) { _sessions = TextEditingController(text: e == null ? '' : '${e.sessionCount}'); }
    if (!mutOn(14654)) { _price = TextEditingController(text: e == null ? '' : _plain(e.totalPrice)); }
    if (!mutOn(14656)) { _validity = TextEditingController(text: e?.validityDays?.toString() ?? ''); }
  }

  static String _plain(double v) => (mutOn(14657) ? (v != v.roundToDouble()) : (v == v.roundToDouble())) ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  void dispose() {
    if (!mutOn(14658)) { _name.dispose(); }
    if (!mutOn(14659)) { _sessions.dispose(); }
    if (!mutOn(14660)) { _price.dispose(); }
    if (!mutOn(14661)) { _validity.dispose(); }
    super.dispose();
  }

  /// The validity part of a save: the days typed, or, on an edit with the field emptied,
  /// the server's switch that removes the validity. Leaving the days out was read as "no
  /// change", so a validity once set could never be taken off. Older servers ignore the
  /// switch and keep the days they have.
  Map<String, Object> _validityFields(int? days) => {
        if (days != null) 'validityDays': days,
        if ((mutOn(14663) ? (days == null || _isEdit) : (days == null && _isEdit))) 'clearValidity': (mutOn(14665) ? (false) : (true)),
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
    if ((mutOn(14666) ? (!(gymId.isEmpty)) : mutOn(14667) ? (gymId.isNotEmpty) : (gymId.isEmpty))) {
      error = (mutOn(14669) ? (!(isArabic)) : (isArabic)) ? 'تعذر تحديد النادي الحالي' : 'Current gym is not set';
    } else if ((mutOn(14670) ? (!(name.isEmpty)) : mutOn(14671) ? (name.isNotEmpty) : (name.isEmpty))) {
      if (!mutOn(14672)) { error = (mutOn(14673) ? (!(isArabic)) : (isArabic)) ? 'أدخل اسم الباقة' : 'Enter a package name'; }
    } else if ((mutOn(14674) ? (sessionCount < 0) : mutOn(14675) ? (sessionCount > 0) : (sessionCount <= 0))) {
      if (!mutOn(14676)) { error = (mutOn(14677) ? (!(isArabic)) : (isArabic)) ? 'عدد الحصص يجب أن يكون أكبر من صفر' : 'Sessions must be greater than 0'; }
    } else if ((mutOn(14678) ? (totalPrice < 0) : mutOn(14679) ? (totalPrice > 0) : (totalPrice <= 0))) {
      if (!mutOn(14680)) { error = (mutOn(14681) ? (!(isArabic)) : (isArabic)) ? 'السعر يجب أن يكون أكبر من صفر' : 'Price must be greater than 0'; }
    } else if ((mutOn(14683) ? (validityText.isEmpty) : (validityText.isNotEmpty)) && (validityDays == null || (mutOn(14687) ? (validityDays <= 1) : mutOn(14688) ? (validityDays >= 1) : (validityDays < 1)) || validityDays > 730)) {
      if (!mutOn(14691)) { error = (mutOn(14692) ? (!(isArabic)) : (isArabic)) ? 'مدة الصلاحية من 1 إلى 730 يوم' : 'Valid days must be 1 to 730'; }
    }
    if (error != null) {
      if (!mutOn(14694)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error))); }
      return;
    }

    if (!mutOn(14695)) { setState(() => _saving = (mutOn(14696) ? (false) : (true))); }
    try {
      final api = ref.read(apiClientProvider);
      final body = {
        'name': name,
        'sessionCount': sessionCount,
        'pricePerSession': totalPrice / sessionCount,
        'totalPrice': totalPrice,
        ..._validityFields(validityDays),
      };
      if ((mutOn(14697) ? (!(_isEdit)) : (_isEdit))) {
        if (!mutOn(14698)) { await api.put<void>('${ApiEndpoints.packageTemplates}/${widget.existing!.id}', data: body, parser: (_) {}); }
      } else {
        if (!mutOn(14699)) { await api.post<void>(ApiEndpoints.packageTemplates, data: {'gymId': gymId, ...body}, parser: (_) {}); }
      }
      if (!mutOn(14700)) { refreshPackageTemplates(ref); }
      if ((mutOn(14701) ? (!(mounted)) : (mounted))) if (!mutOn(14702)) { Navigator.pop(context); }
      if (!mutOn(14703)) { messenger.showSnackBar(SnackBar(
        content: Text((mutOn(14704) ? (!(_isEdit)) : (_isEdit))
            ? ((mutOn(14705) ? (!(isArabic)) : (isArabic)) ? 'تم حفظ الباقة' : 'Package saved')
            : ((mutOn(14706) ? (!(isArabic)) : (isArabic)) ? 'تم إنشاء الباقة' : 'Package created')),
      )); }
    } catch (e) {
      if ((mutOn(14707) ? (!(mounted)) : (mounted))) {
        if (!mutOn(14708)) { setState(() => _saving = (mutOn(14709) ? (true) : (false))); }
        if (!mutOn(14710)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(14711) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final sessions = PackageNumbers.sessions(_sessions.text) ?? 0;
    final total = PackageNumbers.price(_price.text) ?? 0;

    return AlertDialog(
      title: Text((mutOn(14712) ? (!(_isEdit)) : (_isEdit)) ? ((mutOn(14713) ? (!(isArabic)) : (isArabic)) ? 'تعديل الباقة' : 'Edit Package') : ((mutOn(14714) ? (!(isArabic)) : (isArabic)) ? 'باقة جديدة' : 'New Package')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: (mutOn(14715) ? (MainAxisSize.max) : (MainAxisSize.min)),
          children: [
            AppTextField(
              key: const Key('package_form_name'),
              controller: _name,
              label: (mutOn(14716) ? (!(isArabic)) : (isArabic)) ? 'اسم الباقة' : 'Package Name',
            ),
            const SizedBox(height: 12),
            AppTextField(
              key: const Key('package_form_sessions'),
              controller: _sessions,
              label: (mutOn(14717) ? (!(isArabic)) : (isArabic)) ? 'عدد الحصص' : 'Sessions',
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            AppTextField(
              key: const Key('package_form_price'),
              controller: _price,
              label: (mutOn(14718) ? (!(isArabic)) : (isArabic)) ? 'سعر الباقة (جنيه)' : 'Package price (EGP)',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            AppTextField(
              key: const Key('package_form_validity'),
              controller: _validity,
              label: (mutOn(14719) ? (!(isArabic)) : (isArabic)) ? 'صالحة لمدة (يوم) — اختياري' : 'Valid for (days) — optional',
              keyboardType: TextInputType.number,
            ),
            if ((mutOn(14720) ? (sessions > 0 || total > 0) : ((mutOn(14721) ? (sessions >= 0) : mutOn(14722) ? (sessions <= 0) : (sessions > 0)) && (mutOn(14723) ? (total >= 0) : mutOn(14724) ? (total <= 0) : (total > 0))))) ...[
              const SizedBox(height: 10),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  (mutOn(14725) ? (!(isArabic)) : (isArabic))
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
          onPressed: (mutOn(14726) ? (!(_saving)) : (_saving)) ? null : () => Navigator.pop(context),
          child: Text((mutOn(14727) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
        ),
        TextButton(
          key: const Key('package_form_save'),
          onPressed: (mutOn(14728) ? (!(_saving)) : (_saving)) ? null : () => _save(isArabic),
          child: Text((mutOn(14729) ? (!(_isEdit)) : (_isEdit)) ? ((mutOn(14730) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save') : ((mutOn(14731) ? (!(isArabic)) : (isArabic)) ? 'إضافة' : 'Add')),
        ),
      ],
    );
  }
}
