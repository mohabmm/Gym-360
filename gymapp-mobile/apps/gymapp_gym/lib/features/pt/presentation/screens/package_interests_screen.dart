import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/providers.dart';
import '../providers/pt_providers.dart';

/// pt.package_interest — trainees who tapped "I'm interested". The desk calls or WhatsApps
/// them, then sells the package from the member profile (the lead closes itself), or
/// dismisses a lead that will not convert.
class PackageInterestsScreen extends ConsumerWidget {
  const PackageInterestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final leads = ref.watch(pendingInterestsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(isArabic ? 'مهتمون بالباقات' : 'Interested in a package')),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () => ref.refresh(pendingInterestsProvider.future),
        child: leads.when(
          data: (list) => list.isEmpty
              ? ListView(children: [
                  const SizedBox(height: 60),
                  EmptyState(
                    icon: Icons.inbox_outlined,
                    title: isArabic ? 'لا طلبات جديدة' : 'No new requests',
                    subtitle: isArabic
                        ? 'عندما يضغط متدرب «مهتم» يظهر هنا.'
                        : 'When a trainee taps “I’m interested”, they show up here.',
                  ),
                ])
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  itemBuilder: (_, i) => _LeadTile(lead: list[i], isArabic: isArabic),
                ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => AppErrorWidget(
            message: isArabic ? 'تعذر تحميل القائمة' : 'Could not load the list',
            onRetry: () => ref.invalidate(pendingInterestsProvider),
          ),
        ),
      )),
    );
  }
}

class _LeadTile extends ConsumerWidget {
  final PackageInterestLead lead;
  final bool isArabic;
  const _LeadTile({required this.lead, required this.isArabic});

  String get _name => lead.memberName.isEmpty ? (isArabic ? 'متدرب' : 'Trainee') : lead.memberName;

  /// Why they are in the list: a renewal, or the end of a trial.
  String get _reason => switch (lead.source) {
        'Renewal' => isArabic ? 'تجديد' : 'Renewal',
        _ => isArabic ? 'بعد التجربة' : 'After trial',
      };

  /// What they asked for (or what the coach recommends), with the package name they picked.
  String? get _wanted {
    final size = lead.requestedSessions ?? lead.recommendedSessions;
    if (size == null) return null;
    if (lead.requestedSessions == null) return isArabic ? sessionsAr(size) : '$size sessions';
    final named = (lead.requestedPackageName ?? '').trim().isEmpty ? '' : ' (${lead.requestedPackageName!.trim()})';
    if (!isArabic) return 'Wants $size sessions$named';
    return 'عايز ${sessionsAr(size)}${named.isEmpty ? '' : ' (${asName(lead.requestedPackageName!.trim())})'}';
  }

  String _details() {
    final when = DateFormat('d MMM · h:mm a', isArabic ? 'ar' : 'en').format(lead.createdAt.toLocal());
    final wanted = _wanted == null ? '' : ' · $_wanted';
    return isArabic
        ? '$_reason$wanted · المدرب: ${asName(lead.trainerName)} · $when'
        : '$_reason$wanted · Coach: ${lead.trainerName} · $when';
  }

  Future<void> _dismiss(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    // The page may be left before the answer; its ref throws then, the container does not.
    final desk = ProviderScope.containerOf(context, listen: false);
    try {
      await ref.read(apiClientProvider).postVoid(ApiEndpoints.packageInterestDismiss(lead.id));
      desk.invalidate(pendingInterestsProvider);
    } catch (_) {
      messenger.showSnackBar(SnackBar(
        content: Text(isArabic ? 'تعذّر الإغلاق، حاول مرة أخرى' : 'Could not close the lead, please try again'),
      ));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final phone = lead.memberPhone ?? '';
    // The name and what they want get the full width; the actions sit on their own row, each a
    // full-size button, so nothing is squeezed on a narrow phone.
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 6, 6),
      onTap: () => context.push('/members/${lead.memberId}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CircleAvatar(child: Text(_name.characters.first)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(_details(), style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey500)),
              ]),
            ),
            const SizedBox(width: 8),
          ]),
          const SizedBox(height: 4),
          Row(children: [
            // Wraps to a second line on a narrow phone with large text.
            Expanded(
              child: Wrap(children: [
                if (phone.isNotEmpty) ...[
                  TextButton.icon(
                    icon: const Icon(Icons.call_outlined, size: 18),
                    label: Text(isArabic ? 'اتصال' : 'Call'),
                    onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone)),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.chat_outlined, size: 18),
                    label: Text(isArabic ? 'واتساب' : 'WhatsApp'),
                    onPressed: () => launchUrl(whatsAppUri(phone), mode: LaunchMode.externalApplication),
                  ),
                ],
              ]),
            ),
            PopupMenuButton<String>(
              tooltip: isArabic ? 'خيارات' : 'Options',
              onSelected: (_) => _dismiss(context, ref),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'dismiss', child: Text(isArabic ? 'إغلاق الطلب' : 'Close lead')),
              ],
            ),
          ]),
        ],
      ),
    );
  }
}

/// wa.me link for an Egyptian number: digits only, local 01x… becomes 201x….
Uri whatsAppUri(String phone) {
  var digits = phone.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('0')) digits = '2$digits';
  return Uri.parse('https://wa.me/$digits');
}
