import 'package:flutter/material.dart';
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
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final canScan = ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptPackageScan));

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'باقات الحصص' : 'Session Packages'),
        actions: [
          if (canScan)
            IconButton(
              key: const Key('packages_scan'),
              icon: const Icon(Icons.document_scanner_outlined),
              tooltip: isArabic ? 'امسح ورقة الأسعار' : 'Scan price sheet',
              onPressed: () => scanPackageSheet(context, ref),
            ),
          IconButton(
            key: const Key('packages_add'),
            icon: const Icon(Icons.add),
            tooltip: isArabic ? 'باقة جديدة' : 'New package',
            onPressed: () => showPackageTemplateForm(context, ref),
          ),
        ],
      ),
      body: TabletBody(child: templates.when(
        data: (items) {
          if (items.isEmpty) {
            return EmptyState(
              icon: Icons.card_giftcard_outlined,
              title: isArabic ? 'لا توجد باقات' : 'No packages',
              subtitle: canScan
                  ? (isArabic
                      ? 'أضف باقة، أو صوّر ورقة أسعار الجيم وهنقرا الباقات منها'
                      : "Add a package, or photograph the gym's price sheet and we'll read the packages")
                  : (isArabic ? 'أضف باقات للحصص الخاصة' : 'Add session package templates'),
              actionLabel: canScan ? (isArabic ? 'امسح ورقة الأسعار' : 'Scan price sheet') : null,
              onAction: canScan ? () => scanPackageSheet(context, ref) : null,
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
          message: isArabic ? 'خطأ في التحميل' : 'Error loading packages',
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
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(apiClientProvider).put<void>(
            '${ApiEndpoints.packageTemplates}/${widget.template.id}',
            data: {'isActive': active},
            parser: (_) {},
          );
      refreshPackageTemplates(ref);
      messenger.showSnackBar(SnackBar(
        content: Text(active
            ? (isArabic ? 'الباقة ظاهرة للأعضاء' : 'Package visible to members')
            : (isArabic ? 'الباقة مخفية عن الأعضاء' : 'Package hidden from members')),
      ));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(staffErrorText(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pkg = widget.template;
    final theme = Theme.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Opacity(
      opacity: pkg.isActive ? 1 : 0.6,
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
                      isArabic && (pkg.nameAr ?? '').isNotEmpty ? pkg.nameAr! : packageDisplayName(pkg.name, isArabic),
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${isArabic ? sessionsAr(pkg.sessionCount) : '${pkg.sessionCount} sessions'} · '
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
                    if (!pkg.isActive)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          isArabic ? 'مخفية عن الأعضاء' : 'Hidden from members',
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
                onChanged: _busy ? null : _setActive,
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
  if (typed.trim().isEmpty) return true;
  final days = PackageNumbers.sessions(typed);
  return days != null && days >= 1 && days <= 730;
}

String validityRule(bool isArabic) => isArabic ? 'مدة الصلاحية من 1 إلى 730 يوم' : 'Valid days must be 1 to 730';

/// " · valid 40 days" on a package row; nothing when the package has no limit.
String _validity(int? days, bool isArabic) =>
    days == null ? '' : (isArabic ? ' · صالحة ${daysAr(days)}' : ' · valid $days days');

void refreshPackageTemplates(WidgetRef ref) {
  ref.invalidate(managedPackageTemplatesProvider);
  ref.invalidate(packageTemplatesProvider);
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
    _name = TextEditingController(text: e?.name ?? '');
    _sessions = TextEditingController(text: e == null ? '' : '${e.sessionCount}');
    _price = TextEditingController(text: e == null ? '' : _plain(e.totalPrice));
    _validity = TextEditingController(text: e?.validityDays?.toString() ?? '');
  }

  static String _plain(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  void dispose() {
    _name.dispose();
    _sessions.dispose();
    _price.dispose();
    _validity.dispose();
    super.dispose();
  }

  /// The validity part of a save: the days typed, or, on an edit with the field emptied,
  /// the server's switch that removes the validity. Leaving the days out was read as "no
  /// change", so a validity once set could never be taken off. Older servers ignore the
  /// switch and keep the days they have.
  Map<String, Object> _validityFields(int? days) => {
        if (days != null) 'validityDays': days,
        if (days == null && _isEdit) 'clearValidity': true,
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
    if (gymId.isEmpty) {
      error = isArabic ? 'تعذر تحديد النادي الحالي' : 'Current gym is not set';
    } else if (name.isEmpty) {
      error = isArabic ? 'أدخل اسم الباقة' : 'Enter a package name';
    } else if (sessionCount <= 0) {
      error = isArabic ? 'عدد الحصص يجب أن يكون أكبر من صفر' : 'Sessions must be greater than 0';
    } else if (totalPrice <= 0) {
      error = isArabic ? 'السعر يجب أن يكون أكبر من صفر' : 'Price must be greater than 0';
    } else if (!isValidity(_validity.text)) {
      error = validityRule(isArabic);
    }
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    setState(() => _saving = true);
    try {
      final api = ref.read(apiClientProvider);
      final body = {
        'name': name,
        'sessionCount': sessionCount,
        'pricePerSession': totalPrice / sessionCount,
        'totalPrice': totalPrice,
        ..._validityFields(validityDays),
      };
      if (_isEdit) {
        await api.put<void>('${ApiEndpoints.packageTemplates}/${widget.existing!.id}', data: body, parser: (_) {});
      } else {
        await api.post<void>(ApiEndpoints.packageTemplates, data: {'gymId': gymId, ...body}, parser: (_) {});
      }
      refreshPackageTemplates(ref);
      if (mounted) Navigator.pop(context);
      messenger.showSnackBar(SnackBar(
        content: Text(_isEdit
            ? (isArabic ? 'تم حفظ الباقة' : 'Package saved')
            : (isArabic ? 'تم إنشاء الباقة' : 'Package created')),
      ));
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(staffErrorText(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final theme = Theme.of(context);
    final sessions = PackageNumbers.sessions(_sessions.text) ?? 0;
    final total = PackageNumbers.price(_price.text) ?? 0;

    // Closed by a tap beside it while saving, the form could not say that the save failed.
    return PopScope(canPop: !_saving, child: AlertDialog(
      title: Text(_isEdit ? (isArabic ? 'تعديل الباقة' : 'Edit Package') : (isArabic ? 'باقة جديدة' : 'New Package')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(
              key: const Key('package_form_name'),
              controller: _name,
              label: isArabic ? 'اسم الباقة' : 'Package Name',
            ),
            const SizedBox(height: 12),
            AppTextField(
              key: const Key('package_form_sessions'),
              controller: _sessions,
              label: isArabic ? 'عدد الحصص' : 'Sessions',
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            AppTextField(
              key: const Key('package_form_price'),
              controller: _price,
              label: isArabic ? 'سعر الباقة (جنيه)' : 'Package price (EGP)',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            AppTextField(
              key: const Key('package_form_validity'),
              controller: _validity,
              label: isArabic ? 'صالحة لمدة (يوم) — اختياري' : 'Valid for (days) — optional',
              keyboardType: TextInputType.number,
            ),
            if (sessions > 0 && total > 0) ...[
              const SizedBox(height: 10),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  isArabic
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
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text(isArabic ? 'إلغاء' : 'Cancel'),
        ),
        TextButton(
          key: const Key('package_form_save'),
          onPressed: _saving ? null : () => _save(isArabic),
          child: Text(_isEdit ? (isArabic ? 'حفظ' : 'Save') : (isArabic ? 'إضافة' : 'Add')),
        ),
      ],
    ));
  }
}
