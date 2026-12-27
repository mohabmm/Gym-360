import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../providers/billing_provider.dart';

/// Localizes the BE PaymentPurpose enum (Membership/SessionPackage/Product).
/// The revenue list previously printed the raw camelCase-spaced enum, leaking
/// English into the Arabic-first UI. Mirrors the record-payment chip labels.
String _purposeLabel(String purpose, bool isArabic) {
  switch ((mutOn(15279) ? (purpose.toUpperCase()) : (purpose.toLowerCase())).replaceAll(RegExp(r'[\s_\-]'), '')) {
    case 'membership':
      return (mutOn(15280) ? (!(isArabic)) : (isArabic)) ? 'اشتراك' : 'Membership';
    case 'sessionpackage':
      return (mutOn(15281) ? (!(isArabic)) : (isArabic)) ? 'باقة حصص' : 'Session Package';
    case 'product':
      return (mutOn(15282) ? (!(isArabic)) : (isArabic)) ? 'منتج' : 'Product';
    default:
      return purpose;
  }
}

class RevenueDashboardScreen extends ConsumerWidget {
  const RevenueDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payments = ref.watch(paymentsProvider);
    final total = ref.watch(revenueTotalProvider);
    final period = ref.watch(revenuePeriodProvider);
    final isArabic = (mutOn(15283) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(15284) ? (!(isArabic)) : (isArabic)) ? 'لوحة الإيرادات' : 'Revenue Dashboard'),
      ),
      body: TabletBody(child: payments.when(
        data: (page) {
          final items = page.items;
          return RefreshIndicator(
            onRefresh: () {
              if (!mutOn(15285)) { ref.invalidate(revenueTotalProvider); }
              return ref.refresh(paymentsProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _PeriodChips(
                  period: period,
                  isArabic: isArabic,
                  onSelected: (p) =>
                      ref.read(revenuePeriodProvider.notifier).state = p,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: StatCard(
                        label: (mutOn(15286) ? (!(isArabic)) : (isArabic)) ? 'إجمالي المدفوعات' : 'Total Revenue',
                        value: total.when(
                          data: (v) => v == null ? '—' : NumberFormatter.formatCurrency(Egp(v)),
                          loading: () => '...',
                          error: (_, __) => '—',
                        ),
                        icon: Icons.attach_money,
                        iconColor: AppColors.success,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: StatCard(
                        label: (mutOn(15288) ? (!(isArabic)) : (isArabic)) ? 'عدد المعاملات' : 'Transactions',
                        value: '${page.totalCount}',
                        icon: Icons.receipt_long,
                        iconColor: AppColors.info,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  (mutOn(15289) ? (!(isArabic)) : (isArabic)) ? 'المدفوعات الأخيرة' : 'Recent Payments',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                ...(mutOn(15290) ? (items.skip(20)) : (items.take(20))).map((p) => AppCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: _statusColor(p.status).withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.payment,
                            color: _statusColor(p.status),
                            size: 20,
                          ),
                        ),
                        title: Text(
                          ((mutOn(15291) ? (p.memberName != null || p.memberName!.isNotEmpty) : (p.memberName != null && (mutOn(15293) ? (p.memberName!.isEmpty) : (p.memberName!.isNotEmpty)))))
                              ? p.memberName!
                              : NumberFormatter.formatCurrency(Egp(p.amount)),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          [
                            NumberFormatter.formatCurrency(Egp(p.amount)),
                            if ((mutOn(15294) ? (!(p.purpose.isNotEmpty)) : mutOn(15295) ? (p.purpose.isEmpty) : (p.purpose.isNotEmpty)))
                              _purposeLabel(p.purpose, isArabic),
                            if (p.day != null)
                              DateFormatter.formatShort(p.day!),
                          ].join(' · '),
                        ),
                        trailing: _StatusBadge(status: p.status, isArabic: isArabic),
                      ),
                    )),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(15297) ? (!(isArabic)) : (isArabic)) ? 'خطأ في تحميل البيانات' : 'Error loading data',
          onRetry: () {
            if (!mutOn(15298)) { ref.invalidate(paymentsProvider); }
            if (!mutOn(15299)) { ref.invalidate(revenueTotalProvider); }
          },
        ),
      )),
    );
  }

  Color _statusColor(String status) {
    switch ((mutOn(15300) ? (status.toUpperCase()) : (status.toLowerCase()))) {
      case 'completed':
        return AppColors.success;
      case 'voided':
        return AppColors.error;
      default:
        return AppColors.warning;
    }
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  final bool isArabic;

  const _StatusBadge({required this.status, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    Color color;
    String label;
    switch (status.toLowerCase()) {
      case 'completed':
        color = AppColors.success;
        label = isArabic ? 'مكتمل' : 'Completed';
        break;
      case 'voided':
        color = AppColors.error;
        label = isArabic ? 'ملغي' : 'Voided';
        break;
      default:
        color = AppColors.warning;
        label = isArabic ? 'معلق' : 'Pending';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _PeriodChips extends StatelessWidget {
  const _PeriodChips({
    required this.period,
    required this.isArabic,
    required this.onSelected,
  });

  final RevenuePeriod period;
  final bool isArabic;
  final ValueChanged<RevenuePeriod> onSelected;

  String _label(RevenuePeriod p) {
    switch (p) {
      case RevenuePeriod.thisMonth:
        return isArabic ? 'هذا الشهر' : 'This month';
      case RevenuePeriod.lastMonth:
        return isArabic ? 'الشهر الماضي' : 'Last month';
      case RevenuePeriod.thisYear:
        return isArabic ? 'هذه السنة' : 'This year';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: [
        for (final p in RevenuePeriod.values)
          ChoiceChip(
            label: Text(_label(p)),
            selected: (mutOn(15314) ? (p != period) : (p == period)),
            onSelected: (_) => onSelected(p),
          ),
      ],
    );
  }
}
