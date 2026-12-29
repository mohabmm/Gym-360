import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../data/coach_work.dart';

/// «3 عملاء» / "3 clients".
String clientsText(int count, {required bool isArabic}) =>
    isArabic ? _clientsAr.of(count) : '$count ${count == 1 ? 'client' : 'clients'}';

const _clientsAr = ArabicNoun(one: 'عميل واحد', two: 'عميلين', few: 'عملاء', many: 'عميل');

/// «حصتين» / "2 sessions".
String sessionsText(int count, {required bool isArabic}) =>
    isArabic ? sessionsAr(count) : '$count ${count == 1 ? 'session' : 'sessions'}';

/// «باقي 8 حصص» / "8 sessions left".
String clientSessionsLeft(CoachClient client, {required bool isArabic}) {
  final left = sessionsText(client.sessionsLeft, isArabic: isArabic);
  return isArabic ? 'باقي $left' : '$left left';
}

/// What the coach has on hand: how many clients, how much is left to train, this month's sessions,
/// and who the clients are.
class CoachWorkCard extends ConsumerWidget {
  final String coachId;

  const CoachWorkCard({super.key, required this.coachId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return AppCard(
      child: ref.watch(coachWorkProvider(coachId)).when(
            skipLoadingOnReload: true,
            data: (work) => _Work(work: work, isArabic: isArabic),
            loading: () => const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())),
            error: (_, __) => DeskLoadFailed(
              isArabic ? 'ماقدرناش نحمّل العملاء' : 'Could not load the clients',
              onRetry: () => ref.invalidate(coachWorkProvider(coachId)),
            ),
          ),
    );
  }
}

class _Work extends StatelessWidget {
  final CoachWork work;
  final bool isArabic;

  const _Work({required this.work, required this.isArabic});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Number(work.clients.length, isArabic ? 'عملاء معاه' : 'Clients'),
          _Number(work.sessionsLeft, isArabic ? 'حصص باقية ليهم' : 'Sessions left'),
          _Number(work.sessionsThisMonth, isArabic ? 'حصص الشهر ده' : 'Sessions this month'),
        ]),
        if (work.clients.isNotEmpty) const Divider(height: 24),
        for (final client in work.clients) _ClientRow(client: client, isArabic: isArabic),
      ]);
}

class _ClientRow extends StatelessWidget {
  final CoachClient client;
  final bool isArabic;

  const _ClientRow({required this.client, required this.isArabic});

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: AvatarWidget(imageUrl: client.photoUrl, name: client.name, size: 40),
          title: Text(client.name),
          subtitle: Text(clientSessionsLeft(client, isArabic: isArabic)),
          trailing: const Icon(Icons.chevron_right, color: AppColors.grey400),
          onTap: () => context.push('/members/${client.memberId}'),
        ),
      );
}

class _Number extends StatelessWidget {
  final int value;
  final String label;

  const _Number(this.value, this.label);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Column(children: [
        Text('$value', style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        Text(label, style: text.bodySmall, textAlign: TextAlign.center),
      ]),
    );
  }
}
