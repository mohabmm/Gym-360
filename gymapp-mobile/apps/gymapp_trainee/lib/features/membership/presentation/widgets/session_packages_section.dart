import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../home/domain/journey_snapshot.dart';
import '../../../home/presentation/widgets/journey_strings.dart';
import '../../../scheduling/presentation/widgets/pt_conversion_widgets.dart';
import '../providers/membership_providers.dart';
import '../../../../core/friendly_error.dart';
import '../../../../core/last_data.dart';

/// "My packages": the running packages with what is left, then, when none is running, the renew
/// step instead of a dead end, and the finished packages as history.
class SessionPackagesSection extends ConsumerWidget {
  const SessionPackagesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(5026) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final packagesAsync = ref.watch(allPackagesProvider);
    return packagesAsync.when(
      skipError: ref.watch(keepLastDataProvider),
      data: (all) {
        final running = all.where(PackageBalance.isRunning).toList();
        // Newest first: the server lists finished packages oldest first, and "renew" must name
        // the coach and package the member had last.
        final past = PackageBalance.newestFirst(all.where((p) => (mutOn(5027) ? (PackageBalance.isRunning(p)) : (!PackageBalance.isRunning(p)))));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if ((mutOn(5028) ? (!(running.isEmpty)) : mutOn(5029) ? (running.isNotEmpty) : (running.isEmpty)))
              _NoRunningPackage(lastPackage: (mutOn(5030) ? (past.where((p) => !p.isTrial).lastOrNull) : (past.where((p) => (mutOn(5031) ? (p.isTrial) : (!p.isTrial))).firstOrNull)) ?? (mutOn(5032) ? (past.lastOrNull) : (past.firstOrNull)), isArabic: isArabic)
            else
              for (final p in running)
                _RunningPackageCard(package: p, timeToRenew: PackageBalance.of(running).isLow, isArabic: isArabic),
            if ((mutOn(5033) ? (!(past.isNotEmpty)) : mutOn(5034) ? (past.isEmpty) : (past.isNotEmpty))) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text((mutOn(5035) ? (!(isArabic)) : (isArabic)) ? 'باقات سابقة' : 'Past packages',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              ),
              for (final p in past) _PastPackageRow(package: p, isArabic: isArabic),
            ],
          ],
        );
      },
      loading: () => const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
      error: (error, __) => AppErrorWidget(
        message: _loadFailed(error, isArabic: false),
        messageAr: _loadFailed(error, isArabic: true),
        onRetry: () => ref.invalidate(allPackagesProvider),
      ),
    );
  }
}

/// "Couldn't load your packages" with the reason under it, so the member (and whoever they
/// show the screen to) can tell a bad connection from a refusal by the API.
String _loadFailed(Object error, {required bool isArabic}) {
  final title = (mutOn(5036) ? (!(isArabic)) : (isArabic)) ? 'تعذر تحميل باقاتك' : "Couldn't load your packages";
  final code = error is ApiException && ConnectionErrorText.of(error, isArabic: isArabic) == null
      ? ' (${error.errorCode ?? error.statusCode})'
      : '';
  return '$title\n${friendlyError(error, isArabic: isArabic)}$code';
}

String _packageName(SessionPackageModel p, bool isArabic) {
  final name = (p.packageName ?? p.name)?.trim();
  if (name != null && (mutOn(5043) ? (name.isEmpty) : (name.isNotEmpty))) return packageDisplayName(name, isArabic);
  return (mutOn(5044) ? (!(p.isTrial)) : (p.isTrial)) ? ((mutOn(5045) ? (!(isArabic)) : (isArabic)) ? 'تجربة مجانية' : 'Free trial') : ((mutOn(5046) ? (!(isArabic)) : (isArabic)) ? 'باقة حصص' : 'Session package');
}

/// "With Coach X"; null when the package names no coach.
String? _coachLine(SessionPackageModel p, bool isArabic) =>
    ((mutOn(5047) ? ((true)) : ((mutOn(5048) ? (p.trainerName?.trim().isNotEmpty) : (p.trainerName?.trim().isEmpty)) ?? (mutOn(5049) ? (false) : (true))))) ? null : JourneyStrings(isArabic).withCoach(SessionsLeft.ofPackage(p));

class _RunningPackageCard extends StatelessWidget {
  final SessionPackageModel package;

  /// Every running package is almost used up. With a new one bought, the old one asks for nothing.
  final bool timeToRenew;
  final bool isArabic;

  const _RunningPackageCard({required this.package, required this.timeToRenew, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final s = JourneyStrings(isArabic);
    final total = (mutOn(5050) ? (package.totalSessions < 0) : mutOn(5051) ? (package.totalSessions > 0) : (package.totalSessions <= 0)) ? 1 : package.totalSessions;
    final low = (mutOn(5052) ? (timeToRenew || !package.isTrial) : (timeToRenew && (mutOn(5053) ? (package.isTrial) : (!package.isTrial))));
    final expiry = package.expiryDate ?? package.expiresAt;
    final coach = _coachLine(package, isArabic);
    return AppCard(
      key: Key('running_package_${package.id}'),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(_packageName(package, isArabic),
                    style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              if ((mutOn(5054) ? (!(package.isTrial)) : (package.isTrial))) _Tag(text: s.freeTrial, color: AppColors.info),
            ],
          ),
          if (coach != null) Text(coach, style: text.bodySmall?.copyWith(color: context.mutedText)),
          const SizedBox(height: 10),
          Text(s.leftOf(SessionsLeft.ofPackage(package)),
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (package.remainingSessions / total).clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: context.trackFill,
              valueColor: AlwaysStoppedAnimation((mutOn(5056) ? (!(low)) : (low)) ? AppColors.warning : theme.colorScheme.primary),
            ),
          ),
          if (expiry != null) ...[
            const SizedBox(height: 8),
            Text(
              (mutOn(5058) ? (!(isArabic)) : (isArabic))
                  ? 'صالحة لحد ${DateFormat('d/M/yyyy').format(expiry)}'
                  : 'Valid until ${DateFormat('d MMM yyyy').format(expiry)}',
              style: text.bodySmall?.copyWith(color: context.mutedText),
            ),
          ],
          if ((mutOn(5059) ? (!(low)) : (low))) ...[
            const SizedBox(height: 12),
            _Renew(packageId: package.id, label: s.renewWith(SessionsLeft.ofPackage(package)), isArabic: isArabic),
          ],
        ],
      ),
    );
  }
}

/// No running package: never a bare "nothing here". What is saved, and the one step to continue.
class _NoRunningPackage extends StatelessWidget {
  final SessionPackageModel? lastPackage;
  final bool isArabic;

  const _NoRunningPackage({required this.lastPackage, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final last = lastPackage;
    final s = JourneyStrings(isArabic);
    return AppCard(
      key: const Key('no_running_package'),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: theme.colorScheme.primary.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(last == null ? Icons.card_membership_rounded : Icons.autorenew_rounded,
                color: theme.colorScheme.primary, size: 28),
          ),
          const SizedBox(height: 12),
          Text(
            last == null ? ((mutOn(5062) ? (!(isArabic)) : (isArabic)) ? 'لسه مفيش باقة' : 'No package yet') : ((mutOn(5063) ? (!(isArabic)) : (isArabic)) ? 'مفيش باقة شغالة دلوقتي' : 'No running package'),
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            last == null
                ? ((mutOn(5065) ? (!(isArabic)) : (isArabic))
                    ? 'أول ما الاستقبال يحدد مدربك وباقتك، هتلاقيها هنا بعدد الحصص الباقية.'
                    : 'Once the desk sets your coach and package, it shows here with the sessions left.')
                : ((mutOn(5066) ? (!(isArabic)) : (isArabic))
                    ? 'كل حصصك وأرقامك محفوظة. جدّد مع مدربك وكمّل من مكان ما وقفت.'
                    : 'Every session and number is saved. Renew with your coach and pick up where you stopped.'),
            style: text.bodyMedium?.copyWith(color: context.mutedText),
            textAlign: TextAlign.center,
          ),
          if (last != null) ...[
            const SizedBox(height: 16),
            _Renew(packageId: last.id, label: s.renewWith(SessionsLeft.ofPackage(last)), isArabic: isArabic),
          ],
        ],
      ),
    );
  }
}

/// The renew request (pt.package_interest), or the desk line when requests are off.
class _Renew extends ConsumerWidget {
  final String packageId;
  final String label;
  final bool isArabic;

  const _Renew({required this.packageId, required this.label, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if ((mutOn(5068) ? (!(ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptPackageInterest))) : (ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptPackageInterest)))) {
      return InterestButton(packageId: packageId, label: label);
    }
    return Text(JourneyStrings(isArabic).renewAtDesk,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.warning, fontWeight: FontWeight.w600));
  }
}

class _PastPackageRow extends StatelessWidget {
  final SessionPackageModel package;
  final bool isArabic;

  const _PastPackageRow({required this.package, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final s = JourneyStrings(isArabic);
    final coach = _coachLine(package, isArabic);
    // Out of time with sessions left is not the same as used up: the member asks the desk about them.
    final expired = (mutOn(5069) ? (package.status.toLowerCase() != 'expired') : ((mutOn(5070) ? (package.status.toUpperCase()) : (package.status.toLowerCase())) == 'expired'));
    final done = (mutOn(5071) ? (!(expired)) : (expired)) ? ((mutOn(5072) ? (!(isArabic)) : (isArabic)) ? 'مدتها انتهت' : 'Expired') : ((mutOn(5073) ? (!(isArabic)) : (isArabic)) ? 'خلصت' : 'Finished');
    return ListTile(
      key: Key('past_package_${package.id}'),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: CircleAvatar(
        backgroundColor: context.trackFill,
        child: Icon(Icons.check_rounded, color: context.mutedText, size: 20),
      ),
      title: Text(_packageName(package, isArabic), style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
      subtitle: Text([s.size(SessionsLeft.ofPackage(package)), if (coach != null) coach].join(' · ')),
      trailing: Text(done, style: text.bodySmall?.copyWith(color: context.mutedText)),
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final Color color;

  const _Tag({required this.text, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
      );
}
