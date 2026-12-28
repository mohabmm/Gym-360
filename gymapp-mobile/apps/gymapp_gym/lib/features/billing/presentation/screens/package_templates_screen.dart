import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../providers/billing_provider.dart';
import '../widgets/package_form_dialog.dart';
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
            onPressed: () => showPackageTemplateForm(context),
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
      refreshPackageTemplates(ProviderScope.containerOf(context, listen: false));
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
          onTap: () => showPackageTemplateForm(context, existing: pkg),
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
                      '${ref.watch(daysCountProvider) ? _validity(pkg.validityDays, isArabic) : ''}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      moneyText(pkg.totalPrice, isArabic: isArabic),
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

/// " · valid 40 days" on a package row; nothing when the package has no limit.
String _validity(int? days, bool isArabic) =>
    days == null ? '' : (isArabic ? ' · صالحة ${daysAr(days)}' : ' · valid $days days');
