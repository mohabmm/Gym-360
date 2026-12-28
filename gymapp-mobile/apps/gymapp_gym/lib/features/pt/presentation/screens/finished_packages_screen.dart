import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/desk_ui.dart';
import '../providers/pt_providers.dart';
import '../widgets/follow_up_card.dart';

/// Members whose paid package is used up and who have not bought the next one: they disappeared from
/// the running packages and were on no other list, so nobody called them.
class FinishedPackagesScreen extends ConsumerWidget {
  const FinishedPackagesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Scaffold(
      appBar: AppBar(title: Text(isArabic ? 'خلصوا ومجددوش' : 'Finished, not renewed')),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () => ref.refresh(finishedPackagesProvider.future),
        child: ref.watch(finishedPackagesProvider).when(
              skipError: true,
              data: (list) => list.isEmpty ? _nobody(isArabic) : _list(list, isArabic),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => AppErrorWidget(
                message: isArabic ? 'تعذر تحميل القائمة' : 'Could not load the list',
                onRetry: () => ref.invalidate(finishedPackagesProvider),
              ),
            ),
      )),
    );
  }

  Widget _nobody(bool isArabic) => ListView(children: [
        const SizedBox(height: 60),
        EmptyState(
          icon: Icons.verified_outlined,
          title: isArabic ? 'لا أحد في القائمة' : 'Nobody to follow up',
          subtitle: isArabic ? 'لما باقة مدفوعة تخلص من غير تجديد، صاحبها يظهر هنا.' : 'When a paid package ends without a new one, its member shows up here.',
        ),
      ]);

  Widget _list(List<FinishedPackage> list, bool isArabic) {
    final date = DateFormat('d MMM', isArabic ? 'ar' : 'en');
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      itemBuilder: (_, i) => FollowUpCard(
        key: ValueKey('finished-${list[i].packageId}'),
        person: (id: list[i].memberId, name: list[i].memberName, phone: list[i].memberPhone),
        trainerId: list[i].trainerId,
        details: _details(list[i], date.format(list[i].finishedAt), isArabic),
      ),
    );
  }

  String _details(FinishedPackage p, String endedOn, bool isArabic) {
    final ago = daysAgoText(p.daysSinceFinished, isArabic: isArabic);
    return isArabic
        ? 'باقة ${sessionsAr(p.totalSessions)} مع ${asName(coachTitle(p.trainerName, isArabic: true))} · خلصت $endedOn ($ago)'
        : '${p.totalSessions} sessions with ${coachTitle(p.trainerName, isArabic: false)} · used up $endedOn ($ago)';
  }
}
