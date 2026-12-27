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
    final isArabic = (mutOn(15093) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final canScan = ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptPackageScan));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(15094) ? (!(isArabic)) : (isArabic)) ? 'باقات الحصص' : 'Session Packages'),
        actions: [
          if ((mutOn(15095) ? (!(canScan)) : (canScan)))
            IconButton(
              key: const Key('packages_scan'),
              icon: const Icon(Icons.document_scanner_outlined),
              tooltip: (mutOn(15096) ? (!(isArabic)) : (isArabic)) ? 'امسح ورقة الأسعار' : 'Scan price sheet',
              onPressed: () => scanPackageSheet(context, ref),
            ),
          IconButton(
            key: const Key('packages_add'),
            icon: const Icon(Icons.add),
            tooltip: (mutOn(15097) ? (!(isArabic)) : (isArabic)) ? 'باقة جديدة' : 'New package',
            onPressed: () => showPackageTemplateForm(context, ref),
          ),
        ],
      ),
      body: TabletBody(child: templates.when(
        data: (items) {
          if ((mutOn(15098) ? (!(items.isEmpty)) : mutOn(15099) ? (items.isNotEmpty) : (items.isEmpty))) {
            return EmptyState(
              icon: Icons.card_giftcard_outlined,
              title: (mutOn(15100) ? (!(isArabic)) : (isArabic)) ? 'لا توجد باقات' : 'No packages',
              subtitle: (mutOn(15101) ? (!(canScan)) : (canScan))
                  ? ((mutOn(15102) ? (!(isArabic)) : (isArabic))
                      ? 'أضف باقة، أو صوّر ورقة أسعار الجيم وهنقرا الباقات منها'
                      : "Add a package, or photograph the gym's price sheet and we'll read the packages")
                  : ((mutOn(15103) ? (!(isArabic)) : (isArabic)) ? 'أضف باقات للحصص الخاصة' : 'Add session package templates'),
              actionLabel: (mutOn(15104) ? (!(canScan)) : (canScan)) ? ((mutOn(15105) ? (!(isArabic)) : (isArabic)) ? 'امسح ورقة الأسعار' : 'Scan price sheet') : null,
              onAction: (mutOn(15106) ? (!(canScan)) : (canScan)) ? () => scanPackageSheet(context, ref) : null,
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
          message: (mutOn(15107) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading packages',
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
    final isArabic = (mutOn(15108) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final messenger = ScaffoldMessenger.of(context);
    if (!mutOn(15109)) { setState(() => _busy = (mutOn(15110) ? (false) : (true))); }
    try {
      if (!mutOn(15111)) { await ref.read(apiClientProvider).put<void>(
            '${ApiEndpoints.packageTemplates}/${widget.template.id}',
            data: {'isActive': active},
            parser: (_) {},
          ); }
      if (!mutOn(15112)) { refreshPackageTemplates(ref); }
      if (!mutOn(15113)) { messenger.showSnackBar(SnackBar(
        content: Text((mutOn(15114) ? (!(active)) : (active))
            ? ((mutOn(15115) ? (!(isArabic)) : (isArabic)) ? 'الباقة ظاهرة للأعضاء' : 'Package visible to members')
            : ((mutOn(15116) ? (!(isArabic)) : (isArabic)) ? 'الباقة مخفية عن الأعضاء' : 'Package hidden from members')),
      )); }
    } catch (e) {
      if (!mutOn(15117)) { messenger.showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
    } finally {
      if ((mutOn(15118) ? (!(mounted)) : (mounted))) if (!mutOn(15119)) { setState(() => _busy = (mutOn(15120) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pkg = widget.template;
    final theme = Theme.of(context);
    final isArabic = (mutOn(15121) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Opacity(
      opacity: (mutOn(15122) ? (!(pkg.isActive)) : (pkg.isActive)) ? 1 : 0.6,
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
                      (mutOn(15123) ? (isArabic || (pkg.nameAr ?? '').isNotEmpty) : (isArabic && (mutOn(15124) ? ((pkg.nameAr ?? '').isEmpty) : ((pkg.nameAr ?? '').isNotEmpty)))) ? pkg.nameAr! : packageDisplayName(pkg.name, isArabic),
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${(mutOn(15125) ? (!(isArabic)) : (isArabic)) ? sessionsAr(pkg.sessionCount) : '${pkg.sessionCount} sessions'} · '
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
                    if ((mutOn(15126) ? (pkg.isActive) : (!pkg.isActive)))
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          (mutOn(15127) ? (!(isArabic)) : (isArabic)) ? 'مخفية عن الأعضاء' : 'Hidden from members',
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
                onChanged: (mutOn(15128) ? (!(_busy)) : (_busy)) ? null : _setActive,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Whether [typed] can be a package's validity: nothing (no end date), or 1 to 730 days.
bool isValidity(String typed) {
  if ((mutOn(15129) ? (!(typed.trim().isEmpty)) : mutOn(15130) ? (typed.trim().isNotEmpty) : (typed.trim().isEmpty))) return (mutOn(15131) ? (false) : (true));
  final days = PackageNumbers.sessions(typed);
  return days != null && (mutOn(15135) ? (days > 1) : mutOn(15136) ? (days < 1) : (days >= (mutOn(15137) ? (2) : (1)))) && days <= (mutOn(15140) ? (731) : (730));
}

String validityRule(bool isArabic) => (mutOn(15141) ? (!(isArabic)) : (isArabic)) ? 'مدة الصلاحية من 1 إلى 730 يوم' : 'Valid days must be 1 to 730';

/// " · valid 40 days" on a package row; nothing when the package has no limit.
String _validity(int? days, bool isArabic) =>
    days == null ? '' : ((mutOn(15143) ? (!(isArabic)) : (isArabic)) ? ' · صالحة ${daysAr(days)}' : ' · valid $days days');

void refreshPackageTemplates(WidgetRef ref) {
  if (!mutOn(15144)) { ref.invalidate(managedPackageTemplatesProvider); }
  if (!mutOn(15145)) { ref.invalidate(packageTemplatesProvider); }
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
    if (!mutOn(15147)) { _name = TextEditingController(text: e?.name ?? ''); }
    if (!mutOn(15148)) { _sessions = TextEditingController(text: e == null ? '' : '${e.sessionCount}'); }
    if (!mutOn(15150)) { _price = TextEditingController(text: e == null ? '' : _plain(e.totalPrice)); }
    if (!mutOn(15152)) { _validity = TextEditingController(text: e?.validityDays?.toString() ?? ''); }
  }

  static String _plain(double v) => (mutOn(15153) ? (v != v.roundToDouble()) : (v == v.roundToDouble())) ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  void dispose() {
    if (!mutOn(15154)) { _name.dispose(); }
    if (!mutOn(15155)) { _sessions.dispose(); }
    if (!mutOn(15156)) { _price.dispose(); }
    if (!mutOn(15157)) { _validity.dispose(); }
    super.dispose();
  }

  /// The validity part of a save: the days typed, or, on an edit with the field emptied,
  /// the server's switch that removes the validity. Leaving the days out was read as "no
  /// change", so a validity once set could never be taken off. Older servers ignore the
  /// switch and keep the days they have.
  Map<String, Object> _validityFields(int? days) => {
        if (days != null) 'validityDays': days,
        if ((mutOn(15159) ? (days == null || _isEdit) : (days == null && _isEdit))) 'clearValidity': (mutOn(15161) ? (false) : (true)),
      };

  Future<void> _save(bool isArabic) async {
    final ref = widget.parentRef;
    final messenger = ScaffoldMessenger.of(widget.hostContext);
    final name = _name.text.trim();
    final sessionCount = PackageNumbers.sessions(_sessions.text) ?? 0;
    final totalPrice = PackageNumbers.price(_price.text) ?? 0;
    final validityDays = PackageNumbers.sessions(_validity.text);
    final gymId = ref.read(currentGymIdProvider);

    String? error;
    if ((mutOn(15162) ? (!(gymId.isEmpty)) : mutOn(15163) ? (gymId.isNotEmpty) : (gymId.isEmpty))) {
      if (!mutOn(15164)) { error = (mutOn(15165) ? (!(isArabic)) : (isArabic)) ? 'تعذر تحديد النادي الحالي' : 'Current gym is not set'; }
    } else if ((mutOn(15166) ? (!(name.isEmpty)) : mutOn(15167) ? (name.isNotEmpty) : (name.isEmpty))) {
      if (!mutOn(15168)) { error = (mutOn(15169) ? (!(isArabic)) : (isArabic)) ? 'أدخل اسم الباقة' : 'Enter a package name'; }
    } else if ((mutOn(15170) ? (sessionCount < 0) : mutOn(15171) ? (sessionCount > 0) : (sessionCount <= 0))) {
      if (!mutOn(15172)) { error = (mutOn(15173) ? (!(isArabic)) : (isArabic)) ? 'عدد الحصص يجب أن يكون أكبر من صفر' : 'Sessions must be greater than 0'; }
    } else if ((mutOn(15174) ? (totalPrice < 0) : mutOn(15175) ? (totalPrice > 0) : (totalPrice <= 0))) {
      if (!mutOn(15176)) { error = (mutOn(15177) ? (!(isArabic)) : (isArabic)) ? 'السعر يجب أن يكون أكبر من صفر' : 'Price must be greater than 0'; }
    } else if ((mutOn(15178) ? (isValidity(_validity.text)) : (!isValidity(_validity.text)))) {
      if (!mutOn(15179)) { error = validityRule(isArabic); }
    }
    if (error != null) {
      if (!mutOn(15181)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error))); }
      return;
    }

    if (!mutOn(15182)) { setState(() => _saving = (mutOn(15183) ? (false) : (true))); }
    try {
      final api = ref.read(apiClientProvider);
      final body = {
        'name': name,
        'sessionCount': sessionCount,
        'pricePerSession': totalPrice / sessionCount,
        'totalPrice': totalPrice,
        ..._validityFields(validityDays),
      };
      if ((mutOn(15184) ? (!(_isEdit)) : (_isEdit))) {
        if (!mutOn(15185)) { await api.put<void>('${ApiEndpoints.packageTemplates}/${widget.existing!.id}', data: body, parser: (_) {}); }
      } else {
        if (!mutOn(15186)) { await api.post<void>(ApiEndpoints.packageTemplates, data: {'gymId': gymId, ...body}, parser: (_) {}); }
      }
      if (!mutOn(15187)) { refreshPackageTemplates(ref); }
      if ((mutOn(15188) ? (!(mounted)) : (mounted))) if (!mutOn(15189)) { Navigator.pop(context); }
      if (!mutOn(15190)) { messenger.showSnackBar(SnackBar(
        content: Text((mutOn(15191) ? (!(_isEdit)) : (_isEdit))
            ? ((mutOn(15192) ? (!(isArabic)) : (isArabic)) ? 'تم حفظ الباقة' : 'Package saved')
            : ((mutOn(15193) ? (!(isArabic)) : (isArabic)) ? 'تم إنشاء الباقة' : 'Package created')),
      )); }
    } catch (e) {
      if ((mutOn(15194) ? (!(mounted)) : (mounted))) {
        if (!mutOn(15195)) { setState(() => _saving = (mutOn(15196) ? (true) : (false))); }
        if (!mutOn(15197)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(15198) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final sessions = PackageNumbers.sessions(_sessions.text) ?? 0;
    final total = PackageNumbers.price(_price.text) ?? 0;

    // Closed by a tap beside it while saving, the form could not say that the save failed.
    return PopScope(canPop: (mutOn(15199) ? (_saving) : (!_saving)), child: AlertDialog(
      title: Text((mutOn(15200) ? (!(_isEdit)) : (_isEdit)) ? ((mutOn(15201) ? (!(isArabic)) : (isArabic)) ? 'تعديل الباقة' : 'Edit Package') : ((mutOn(15202) ? (!(isArabic)) : (isArabic)) ? 'باقة جديدة' : 'New Package')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: (mutOn(15203) ? (MainAxisSize.max) : (MainAxisSize.min)),
          children: [
            AppTextField(
              key: const Key('package_form_name'),
              controller: _name,
              label: (mutOn(15204) ? (!(isArabic)) : (isArabic)) ? 'اسم الباقة' : 'Package Name',
            ),
            const SizedBox(height: 12),
            AppTextField(
              key: const Key('package_form_sessions'),
              controller: _sessions,
              label: (mutOn(15205) ? (!(isArabic)) : (isArabic)) ? 'عدد الحصص' : 'Sessions',
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            AppTextField(
              key: const Key('package_form_price'),
              controller: _price,
              label: (mutOn(15206) ? (!(isArabic)) : (isArabic)) ? 'سعر الباقة (جنيه)' : 'Package price (EGP)',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            AppTextField(
              key: const Key('package_form_validity'),
              controller: _validity,
              label: (mutOn(15207) ? (!(isArabic)) : (isArabic)) ? 'صالحة لمدة (يوم) — اختياري' : 'Valid for (days) — optional',
              keyboardType: TextInputType.number,
            ),
            if ((mutOn(15208) ? (sessions > 0 || total > 0) : ((mutOn(15209) ? (sessions >= 0) : mutOn(15210) ? (sessions <= 0) : (sessions > 0)) && (mutOn(15211) ? (total >= 0) : mutOn(15212) ? (total <= 0) : (total > 0))))) ...[
              const SizedBox(height: 10),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  (mutOn(15213) ? (!(isArabic)) : (isArabic))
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
          onPressed: (mutOn(15214) ? (!(_saving)) : (_saving)) ? null : () => Navigator.pop(context),
          child: Text((mutOn(15215) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
        ),
        TextButton(
          key: const Key('package_form_save'),
          onPressed: (mutOn(15216) ? (!(_saving)) : (_saving)) ? null : () => _save(isArabic),
          child: Text((mutOn(15217) ? (!(_isEdit)) : (_isEdit)) ? ((mutOn(15218) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save') : ((mutOn(15219) ? (!(isArabic)) : (isArabic)) ? 'إضافة' : 'Add')),
        ),
      ],
    ));
  }
}
