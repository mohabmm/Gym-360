import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../billing/presentation/providers/billing_provider.dart';
import '../../../billing/presentation/screens/active_packages_screen.dart';

/// The short lists of members the desk works through: who is about to finish, and who still owes.
enum PackageList {
  finishing,
  owing;

  String label({required bool isArabic}) => switch (this) {
        finishing => isArabic ? 'قربوا يخلصوا' : 'Finishing soon',
        owing => isArabic ? 'عليهم فلوس' : 'Still owe',
      };

  AutoDisposeFutureProvider<List<SessionPackageModel>> get _source => this == finishing ? activePackagesProvider : owedPackagesProvider;

  bool _has(SessionPackageModel p) => this == owing || p.isRunningLow;
}

/// One of the short lists, each member with their package and its money.
class MembersByPackage extends ConsumerWidget {
  final PackageList list;

  const MembersByPackage(this.list, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return RefreshIndicator(
      onRefresh: () => ref.refresh(list._source.future),
      child: ref.watch(list._source).when(
            skipError: true,
            data: (all) => _rows(packagesByFewestLeft([...all.where(list._has)]), isArabic),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => AppErrorWidget(
              message: isArabic ? 'خطأ في تحميل الأعضاء' : 'Error loading members',
              onRetry: () => ref.invalidate(list._source),
            ),
          ),
    );
  }

  Widget _rows(List<SessionPackageModel> packages, bool isArabic) {
    if (packages.isEmpty) {
      return ListView(children: [
        const SizedBox(height: 60),
        EmptyState(icon: Icons.verified_outlined, title: isArabic ? 'مفيش حد هنا دلوقتي' : 'Nobody here now'),
      ]);
    }
    return ListView.builder(
      // Room under the last row so the add button never covers it.
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      itemCount: packages.length,
      itemBuilder: (_, i) => PackageCard(package: packages[i], isArabic: isArabic),
    );
  }
}
