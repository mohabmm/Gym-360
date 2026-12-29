import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../members/presentation/providers/members_provider.dart';
import '../../../members/presentation/widgets/member_packages_card.dart';
import '../corrections/package_correction_texts.dart';
import '../corrections/wrong_sale_sheet.dart';
import '../providers/billing_provider.dart';
import '../widgets/package_money_sheet.dart';

/// Fewest sessions left first: the members the desk should talk to about renewing.
List<SessionPackageModel> packagesByFewestLeft(List<SessionPackageModel> packages) =>
    [...packages]..sort((a, b) => a.remainingSessions.compareTo(b.remainingSessions));

/// How much of the package is left, from 0 to 1.
double _shareLeft(SessionPackageModel pkg) =>
    pkg.totalSessions > 0 ? (pkg.remainingSessions / pkg.totalSessions).clamp(0.0, 1.0) : 0.0;

/// "12 sessions · Coach Omar"; empty when neither is known.
String _nameAndCoach(SessionPackageModel pkg, bool isArabic) {
  final name = (pkg.packageName ?? pkg.name ?? '').trim();
  final coach = (pkg.trainerName ?? '').trim();
  return [
    if (name.isNotEmpty) packageDisplayName(name, isArabic),
    if (coach.isNotEmpty) coachTitle(coach, isArabic: isArabic),
  ].join(' · ');
}

/// The latest cancelled first.
List<SessionPackageModel> _byDayCancelled(List<SessionPackageModel> packages) {
  final never = DateTime(0);
  return [...packages]..sort((a, b) => (b.cancelledAt ?? never).compareTo(a.cancelledAt ?? never));
}

enum _Which { running, owed, cancelled }

/// The running packages, everybody with money still to pay (also after the last session), or the ones
/// whose rest was cancelled: what was put right can always be found again.
class ActivePackagesScreen extends ConsumerStatefulWidget {
  const ActivePackagesScreen({super.key});

  @override
  ConsumerState<ActivePackagesScreen> createState() => _ActivePackagesScreenState();
}

class _ActivePackagesScreenState extends ConsumerState<ActivePackagesScreen> {
  _Which _which = _Which.running;

  AutoDisposeFutureProvider<List<SessionPackageModel>> get _shown => switch (_which) {
        _Which.running => activePackagesProvider,
        _Which.owed => owedPackagesProvider,
        _Which.cancelled => cancelledPackagesProvider,
      };

  List<SessionPackageModel> _inOrder(List<SessionPackageModel> packages) =>
      _which == _Which.cancelled ? _byDayCancelled(packages) : packagesByFewestLeft(packages);

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  String get _title => switch (_which) {
        _Which.running => _isArabic ? 'الباقات النشطة' : 'Active Packages',
        _Which.owed => _isArabic ? 'باقات عليها فلوس' : 'Packages with money to pay',
        _Which.cancelled => _isArabic ? 'باقات اتلغى باقيها' : 'Cancelled packages',
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_title),
      ),
      body: TabletBody(child: Column(children: [
        _filter(),
        Expanded(
          child: ref.watch(_shown).when(
                skipError: true,
                data: (packages) => packages.isEmpty ? _nobody() : _list(_inOrder(packages)),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => AppErrorWidget(
                  message: _isArabic ? 'خطأ في التحميل' : 'Error loading packages',
                  onRetry: () => ref.invalidate(_shown),
                ),
              ),
        ),
      ])),
    );
  }

  Widget _filter() {
    ChoiceChip choice(String text, _Which which) => ChoiceChip(
          key: ValueKey('packages-${which.name}'),
          label: Text(text),
          selected: _which == which,
          onSelected: (_) => setState(() => _which = which),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Wrap(spacing: 8, children: [
          choice(_isArabic ? 'النشطة' : 'Active', _Which.running),
          choice(_isArabic ? 'عليهم فلوس' : 'Still owe', _Which.owed),
          choice(_isArabic ? 'اتلغى الباقي' : 'Cancelled', _Which.cancelled),
        ]),
      ),
    );
  }

  Widget _nobody() => switch (_which) {
        _Which.running =>
          EmptyState(icon: Icons.card_giftcard_outlined, title: _isArabic ? 'لا توجد باقات نشطة' : 'No active packages'),
        _Which.owed => EmptyState(
            icon: Icons.payments_outlined, title: _isArabic ? 'مفيش حد عليه فلوس باقات' : 'Nobody owes anything on a package'),
        _Which.cancelled =>
          EmptyState(icon: Icons.undo_rounded, title: _isArabic ? 'مفيش باقات اتلغت' : 'No package was cancelled'),
      };

  Widget _list(List<SessionPackageModel> packages) => RefreshIndicator(
        onRefresh: () => ref.refresh(_shown.future),
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: packages.length,
          itemBuilder: (context, index) => PackageCard(package: packages[index], isArabic: _isArabic),
        ),
      );
}

/// One member's package: whose, with which coach, how many sessions are left and its money.
class PackageCard extends StatelessWidget {
  final SessionPackageModel package;
  final bool isArabic;

  PackageCard({required this.package, required this.isArabic}) : super(key: ValueKey('active-package-${package.id}'));

  /// Straight to the member: renew, call or check their sessions. Somebody who left has no page any
  /// more, so their money opens instead.
  VoidCallback? _onTap(BuildContext context) {
    if (package.memberLeft) return () => showPackageMoney(context, package);
    return package.memberId.isEmpty ? null : () => context.push('/members/${package.memberId}');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final details = _nameAndCoach(package, isArabic);
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      onTap: _onTap(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MemberName(package: package, isArabic: isArabic),
          if (package.memberLeft) ...[
            const SizedBox(height: 6),
            DeskPill(isArabic ? 'مبقاش في الأعضاء' : 'No longer a member', color: AppColors.grey500),
          ],
          if (details.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              details,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(color: context.mutedText),
            ),
          ],
          const SizedBox(height: 10),
          if (!package.isCancelled) _SessionsLeft(package: package, isArabic: isArabic),
          PackageCorrectionLines(package),
          if (package.moneyState != null) ...[const SizedBox(height: 10), PackageMoneyRow(package)],
          WrongSaleButton(package),
        ],
      ),
    );
  }
}

/// What the desk acts on first: how many sessions are left.
class _SessionsLeft extends StatelessWidget {
  final SessionPackageModel package;
  final bool isArabic;

  const _SessionsLeft({required this.package, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final color = sessionsLeftColor(package);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
        sessionsLeftText(package, isArabic: isArabic),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: context.wordsIn(color), fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: LinearProgressIndicator(
          minHeight: 6,
          value: _shareLeft(package),
          backgroundColor: AppColors.grey200,
          valueColor: AlwaysStoppedAnimation<Color>(color),
        ),
      ),
    ]);
  }
}

/// The member's name: from the package when the API sends it, else looked up (the gym-wide
/// package list carries only the member's id), else a plain "Member".
class _MemberName extends ConsumerWidget {
  final SessionPackageModel package;
  final bool isArabic;

  const _MemberName({required this.package, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var name = package.memberName?.trim() ?? '';
    if (name.isEmpty && package.memberId.isNotEmpty) {
      final member = ref.watch(memberDetailProvider(package.memberId)).valueOrNull;
      if (member != null) name = '${member.firstName} ${member.lastName}'.trim();
    }
    return Text(
      name.isEmpty ? (isArabic ? 'عضو' : 'Member') : name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
    );
  }
}
