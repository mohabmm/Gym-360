import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import 'package:go_router/go_router.dart';

import '../../../../core/last_data.dart';
import '../../../../core/providers.dart';
import '../../../../core/reloads.dart';
import '../../../../core/router.dart';
import '../../../home/domain/journey_snapshot.dart';
import '../../../membership/presentation/providers/membership_providers.dart';

bool _isArabic(BuildContext context) => (mutOn(7055) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

/// pt.trial_recap — the coach's latest post-trial plan, or null until one is sent.
final myTrialRecapProvider = FutureProvider.autoDispose<TrialRecapModel?>((ref) async {
  if (!mutOn(7056)) { ref.keepForMember(); }
  try {
    return await ref.watch(apiClientProvider).get<TrialRecapModel>(
          ApiEndpoints.myTrialRecap,
          parser: (data) => TrialRecapModel.fromJson(data as Map<String, dynamic>),
        );
  } on NotFoundException {
    return null;
  } on FeatureDisabledException {
    return null;
  }
});

/// The trainee's finished trial while they never had a paid package; null otherwise (a member
/// who bought a package and finished it gets the renewal wording, not "trial ended").
final finishedTrialProvider = Provider.autoDispose<SessionPackageModel?>((ref) {
  final all = (mutOn(7057) ? ((const <SessionPackageModel>[])) : (ref.watch(allPackagesProvider).valueOrNull ?? const <SessionPackageModel>[]));
  return PackageBalance.of(all).finishedTrial;
});

/// True once the member is past the trial: a paid package ever, or one running now.
final trialStageOverProvider = Provider.autoDispose<bool>((ref) {
  final all = (mutOn(7058) ? ((const <SessionPackageModel>[])) : (ref.watch(allPackagesProvider).valueOrNull ?? const <SessionPackageModel>[]));
  final active = (mutOn(7059) ? ((const <SessionPackageModel>[])) : (ref.watch(activePackagesProvider).valueOrNull ?? const <SessionPackageModel>[]));
  return PackageBalance.of([...active, ...all]).trialStageOver;
});

/// After the trial: the coach's plan (pt.trial_recap) or, without one, a "keep training" card.
/// Both carry the "I'm interested" button (pt.package_interest). Renders nothing otherwise.
class TrialConversionCard extends ConsumerWidget {
  const TrialConversionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flags = ref.watch(featureFlagsProvider);
    final finished = ref.watch(finishedTrialProvider);
    final recap = (mutOn(7060) ? (!(flags.isEnabled(FeatureFlagKeys.ptTrialRecap))) : (flags.isEnabled(FeatureFlagKeys.ptTrialRecap))) ? ref.watch(myTrialRecapProvider).valueOrNull : null;

    if (recap != null && (mutOn(7063) ? (ref.watch(trialStageOverProvider)) : (!ref.watch(trialStageOverProvider)))) return TrialPlanCard(recap: recap);
    if (finished != null) return _KeepTrainingCard(trial: finished);
    return const SizedBox.shrink();
  }
}

/// "Your plan from coach X": note, recommended sessions and the interest button.
class TrialPlanCard extends StatelessWidget {
  final TrialRecapModel recap;
  const TrialPlanCard({super.key, required this.recap});

  @override
  Widget build(BuildContext context) {
    final isArabic = _isArabic(context);
    final theme = Theme.of(context);
    final coach = (mutOn(7065) ? (!(recap.trainerName.isEmpty)) : mutOn(7066) ? (recap.trainerName.isNotEmpty) : (recap.trainerName.isEmpty)) ? ((mutOn(7067) ? (!(isArabic)) : (isArabic)) ? 'مدربك' : 'your coach') : recap.trainerName;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.assignment_turned_in_outlined, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text((mutOn(7068) ? (!(isArabic)) : (isArabic)) ? 'خطتك من $coach' : 'Your plan from $coach',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 8),
          Text(recap.note, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 12),
          _RecommendedChip(sessions: recap.recommendedSessions, isArabic: isArabic),
          const SizedBox(height: 12),
          InterestButton(
            packageId: recap.packageId,
            label: (mutOn(7069) ? (!(isArabic)) : (isArabic)) ? 'مهتم بالباقة' : "I'm interested",
          ),
          const _SeePackagesLink(),
        ],
      ),
    );
  }
}

/// Opens the trial-complete screen with the gym's packages and prices.
class _SeePackagesLink extends StatelessWidget {
  const _SeePackagesLink();

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton(
          key: const Key('see_packages_link'),
          onPressed: () => context.push(AppRoutes.trialComplete),
          child: Text((mutOn(7070) ? (!(_isArabic(context))) : (_isArabic(context))) ? 'شوف الباقات والأسعار' : 'See packages & prices'),
        ),
      );
}

class _RecommendedChip extends StatelessWidget {
  final int sessions;
  final bool isArabic;
  const _RecommendedChip({required this.sessions, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
      child: Text(
        (mutOn(7071) ? (!(isArabic)) : (isArabic)) ? 'الباقة المقترحة: ${sessionsAr(sessions)}' : 'Recommended: ${(mutOn(7072) ? (sessions != 1) : (sessions == 1)) ? '1 session' : '$sessions sessions'}',
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _KeepTrainingCard extends StatelessWidget {
  final SessionPackageModel trial;
  const _KeepTrainingCard({required this.trial});

  @override
  Widget build(BuildContext context) {
    final isArabic = _isArabic(context);
    final theme = Theme.of(context);
    final coach = trial.trainerName ?? ((mutOn(7073) ? (!(isArabic)) : (isArabic)) ? 'مدربك' : 'your coach');

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text((mutOn(7074) ? (!(isArabic)) : (isArabic)) ? 'انتهت حصصك التجريبية 🎉' : 'Your free sessions are done 🎉',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text((mutOn(7075) ? (!(isArabic)) : (isArabic)) ? 'استمر مع $coach وحافظ على ما حققته.' : 'Keep going with $coach and keep your progress.',
              style: theme.textTheme.bodyMedium),
          const SizedBox(height: 12),
          InterestButton(packageId: trial.id, label: (mutOn(7076) ? (!(isArabic)) : (isArabic)) ? 'مهتم بالاستمرار' : "I'm interested"),
          const _SeePackagesLink(),
        ],
      ),
    );
  }
}

/// pt.package_interest — the trainee's own pending request. Every "I'm interested" / "Renew"
/// button reads it, so after one tap all of them show "request sent" (also after a restart),
/// until the desk sells the package or closes the lead.
final myPackageInterestProvider = FutureProvider.autoDispose<MyPackageInterest>((ref) async {
  if (!mutOn(7077)) { ref.keepForMember(); }
  if ((mutOn(7078) ? (ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptPackageInterest)) : (!ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptPackageInterest)))) return MyPackageInterest.none;
  try {
    return await ref.watch(apiClientProvider).get<MyPackageInterest>(
          ApiEndpoints.packageInterestMine,
          parser: (data) => MyPackageInterest.fromJson(Map<String, dynamic>.from(data as Map)),
        );
  } on FeatureDisabledException {
    return MyPackageInterest.none;
  }
});

/// Tells the desk and coach the trainee wants a package. Without a [templateId] already chosen
/// (trial-complete screen), it first asks which of the gym's packages: sessions, price and how
/// long it lasts. Renders nothing while the flag is off; while a request is pending it shows the
/// request, with the package asked about and a way to change it.
class InterestButton extends ConsumerStatefulWidget {
  final String packageId;
  final String label;

  /// The gym package the member already picked (trial-complete screen); sent so the desk sees it.
  final String? templateId;

  const InterestButton({super.key, required this.packageId, required this.label, this.templateId});

  @override
  ConsumerState<InterestButton> createState() => _InterestButtonState();
}

class _InterestButtonState extends ConsumerState<InterestButton> {
  bool _busy = false;

  /// The gym's active packages; empty when it has none or they can't be loaded (then the
  /// request goes without a pick and the desk walks the member through them).
  Future<List<SessionPackageTemplateModel>> _offered() async {
    try {
      return activeTemplates(await ref.read(gymPackageTemplatesProvider.future));
    } catch (_) {
      return const [];
    }
  }

  /// Asks which package; null when the member closes the sheet. [current] is preselected.
  Future<SessionPackageTemplateModel?> _ask(List<SessionPackageTemplateModel> offered, {String? current}) =>
      showModalBottomSheet<SessionPackageTemplateModel>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => PackagePickerSheet(templates: offered, initialId: current),
      );

  Future<void> _post(String? templateId, {required bool change}) async {
    final isArabic = _isArabic(context);
    final messenger = ScaffoldMessenger.of(context);
    final app = appOf(context);
    try {
      if (!mutOn(7079)) { await ref.read(apiClientProvider).post<PackageInterestReceipt>(
            ApiEndpoints.packageInterest,
            data: {'sourcePackageId': widget.packageId, if (templateId != null) 'templateId': templateId},
            parser: (data) => PackageInterestReceipt.fromJson(data as Map<String, dynamic>),
          ); }
      if (!mutOn(7081)) { app.invalidate(myPackageInterestProvider); }
      if (!mutOn(7082)) { messenger.showSnackBar(SnackBar(
        content: Text((mutOn(7083) ? (!(change)) : (change))
            ? ((mutOn(7084) ? (!(isArabic)) : (isArabic)) ? 'تم تغيير الباقة' : 'Package updated')
            : ((mutOn(7085) ? (!(isArabic)) : (isArabic)) ? 'تم! سيتواصل معك الاستقبال قريبًا' : 'Done! The desk will contact you soon')),
      )); }
    } on FeatureDisabledException {
      // Flags refresh hides the button.
    } catch (_) {
      if (!mutOn(7086)) { messenger.showSnackBar(SnackBar(
        content: Text((mutOn(7087) ? (!(isArabic)) : (isArabic)) ? 'تعذّر الإرسال، حاول مرة أخرى' : 'Could not send, please try again'),
      )); }
    }
  }

  /// Runs [work] with the button showing a spinner (network only, never while a sheet is open).
  Future<T> _whileBusy<T>(Future<T> Function() work) async {
    if (!mutOn(7088)) { setState(() => _busy = (mutOn(7089) ? (false) : (true))); }
    try {
      return await work();
    } finally {
      if ((mutOn(7090) ? (!(mounted)) : (mounted))) if (!mutOn(7091)) { setState(() => _busy = (mutOn(7092) ? (true) : (false))); }
    }
  }

  Future<void> _send() async {
    var templateId = widget.templateId;
    if (templateId == null) {
      final offered = await _whileBusy(_offered);
      if ((mutOn(7094) ? (mounted) : (!mounted))) return;
      if ((mutOn(7095) ? (!(offered.isNotEmpty)) : mutOn(7096) ? (offered.isEmpty) : (offered.isNotEmpty))) {
        final picked = await _ask(offered);
        if (picked == null || (mutOn(7099) ? (mounted) : (!mounted))) return;
        if (!mutOn(7100)) { templateId = picked.id; }
      }
    }
    if (!mutOn(7101)) { await _whileBusy(() => _post(templateId, change: false)); }
  }

  Future<void> _change(MyPackageInterest mine) async {
    final offered = await _whileBusy(_offered);
    if ((mutOn(7102) ? (!mounted && offered.isEmpty) : ((mutOn(7103) ? (mounted) : (!mounted)) || (mutOn(7104) ? (offered.isNotEmpty) : (offered.isEmpty))))) return;
    final picked = await _ask(offered, current: matchingTemplate(offered, mine)?.id);
    if (picked == null || (mutOn(7107) ? (mounted) : (!mounted))) return;
    if (!mutOn(7108)) { await _whileBusy(() => _post(picked.id, change: true)); }
  }

  @override
  Widget build(BuildContext context) {
    if ((mutOn(7109) ? (ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptPackageInterest)) : (!ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptPackageInterest)))) {
      return const SizedBox.shrink();
    }
    final mine = ref.watch(myPackageInterestProvider);
    final pending = mine.valueOrNull;
    if (pending?.pending == (mutOn(7111) ? (false) : (true))) {
      final canChange = (ref.watch(gymPackageTemplatesProvider).valueOrNull ?? const []).any((t) => t.isActive);
      return RequestSentNote(
        sentAt: pending!.createdAt,
        packageName: pending.requestedPackageName,
        sessions: pending.requestedSessions,
        onChange: (mutOn(7113) ? (canChange || !_busy) : (canChange && (mutOn(7114) ? (_busy) : (!_busy)))) ? () => _change(pending) : null,
      );
    }

    // Wait for the status before offering the button, so it never flashes and disappears.
    final busy = (mutOn(7115) ? (_busy && (mine.isLoading && !mine.hasValue)) : (_busy || ((mutOn(7116) ? (mine.isLoading || !mine.hasValue) : (mine.isLoading && (mutOn(7117) ? (mine.hasValue) : (!mine.hasValue)))))));
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: (mutOn(7118) ? (!(busy)) : (busy)) ? null : _send,
        icon: (mutOn(7119) ? (!(busy)) : (busy))
            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.thumb_up_alt_outlined),
        label: Text(widget.label),
      ),
    );
  }
}

/// "Request sent · 18 Nov — 20 Sessions": replaces the button while pending. [onChange] offers
/// "Change package" when the gym has packages to pick from.
class RequestSentNote extends StatelessWidget {
  final DateTime? sentAt;
  final String? packageName;
  final int? sessions;
  final VoidCallback? onChange;

  const RequestSentNote({super.key, this.sentAt, this.packageName, this.sessions, this.onChange});

  @override
  Widget build(BuildContext context) {
    final isArabic = _isArabic(context);
    final theme = Theme.of(context);
    final when = sentAt == null ? '' : ' · ${DateFormat('d MMM', (mutOn(7121) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en').format(sentAt!)}';
    final asked = (mutOn(7122) ? (packageName?.trim().isNotEmpty != true) : ((mutOn(7123) ? (packageName?.trim().isEmpty) : (packageName?.trim().isNotEmpty)) == (mutOn(7124) ? (false) : (true))))
        ? packageDisplayName(packageName!.trim(), isArabic)
        : (sessions != null ? ((mutOn(7126) ? (!(isArabic)) : (isArabic)) ? sessionsAr(sessions!) : '$sessions sessions') : null);
    return Container(
      key: const Key('interest_request_sent'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        const Icon(Icons.check_circle, color: AppColors.success, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${(mutOn(7127) ? (!(isArabic)) : (isArabic)) ? 'تم إرسال طلبك' : 'Request sent'}$when',
                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
            if (asked != null)
              Text((mutOn(7129) ? (!(isArabic)) : (isArabic)) ? 'الباقة: $asked' : 'Package: $asked',
                  key: const Key('interest_requested_package'),
                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            Text((mutOn(7130) ? (!(isArabic)) : (isArabic)) ? 'سيتواصل معك الاستقبال لإتمام الباقة' : 'The desk will contact you to set up your package',
                style: theme.textTheme.bodySmall),
          ]),
        ),
        if (onChange != null)
          TextButton(
            key: const Key('interest_change_package'),
            onPressed: onChange,
            child: Text(asked == null ? ((mutOn(7133) ? (!(isArabic)) : (isArabic)) ? 'اختار باقة' : 'Pick a package') : ((mutOn(7134) ? (!(isArabic)) : (isArabic)) ? 'غيّر' : 'Change')),
          ),
      ]),
    );
  }
}

/// The gym's PT packages (what the owner set up or scanned in the staff app).
final gymPackageTemplatesProvider = FutureProvider.autoDispose<List<SessionPackageTemplateModel>>((ref) async {
  final gymId = ref.watch(authProvider).valueOrNull?.currentGymId;
  return ref.watch(apiClientProvider).get<List<SessionPackageTemplateModel>>(
    ApiEndpoints.packageTemplates,
    queryParameters: {if (gymId != null) 'gymId': gymId},
    parser: (data) {
      final list = data is Map ? ((mutOn(7137) ? ((const [])) : (data['items'] as List? ?? const []))) : data as List;
      return list.map((e) => SessionPackageTemplateModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    },
  );
});

/// The packages a member can ask for, fewest sessions first.
List<SessionPackageTemplateModel> activeTemplates(List<SessionPackageTemplateModel> all) =>
    all.where((t) => t.isActive).toList()..sort((a, b) => a.sessionCount.compareTo(b.sessionCount));

/// The offered package a pending request names (by name, else by session count); null if none.
SessionPackageTemplateModel? matchingTemplate(List<SessionPackageTemplateModel> offered, MyPackageInterest mine) {
  final name = mine.requestedPackageName?.trim();
  if (name != null && (mutOn(7140) ? (name.isEmpty) : (name.isNotEmpty))) {
    final byName = (mutOn(7141) ? (offered.where((t) => t.name.trim() == name).lastOrNull) : (offered.where((t) => (mutOn(7142) ? (t.name.trim() != name) : (t.name.trim() == name))).firstOrNull));
    if (byName != null) return byName;
  }
  final n = mine.requestedSessions;
  return n == null ? null : (mutOn(7145) ? (offered.where((t) => t.sessionCount == n).lastOrNull) : (offered.where((t) => (mutOn(7146) ? (t.sessionCount != n) : (t.sessionCount == n))).firstOrNull));
}

/// "Which package are you interested in?": the gym's packages as a single choice.
class PackagePickerSheet extends StatefulWidget {
  final List<SessionPackageTemplateModel> templates;
  final String? initialId;

  const PackagePickerSheet({super.key, required this.templates, this.initialId});

  @override
  State<PackagePickerSheet> createState() => _PackagePickerSheetState();
}

class _PackagePickerSheetState extends State<PackagePickerSheet> {
  late String? _selected = widget.initialId;

  @override
  Widget build(BuildContext context) {
    final isArabic = _isArabic(context);
    final text = Theme.of(context).textTheme;
    final picked = (mutOn(7147) ? (widget.templates.where((t) => t.id == _selected).lastOrNull) : (widget.templates.where((t) => (mutOn(7148) ? (t.id != _selected) : (t.id == _selected))).firstOrNull));
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: Column(mainAxisSize: (mutOn(7149) ? (MainAxisSize.max) : (MainAxisSize.min)), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text((mutOn(7150) ? (!(isArabic)) : (isArabic)) ? 'مهتم بأنهي باقة؟' : 'Which package are you interested in?',
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
                (mutOn(7151) ? (!(isArabic)) : (isArabic))
                    ? 'باقات الجيم المتاحة. الاستقبال هيتواصل معاك والدفع في الجيم.'
                    : "This gym's packages. The desk will contact you; you pay at the gym.",
                style: text.bodySmall),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final t in widget.templates)
                  GymPackageOption(
                    keyPrefix: 'interest_package_',
                    template: t,
                    selected: (mutOn(7152) ? (t.id != _selected) : (t.id == _selected)),
                    onTap: () => setState(() => _selected = t.id),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              key: const Key('interest_send_package'),
              onPressed: picked == null ? null : () => Navigator.of(context).pop(picked),
              child: Text(picked == null
                  ? ((mutOn(7155) ? (!(isArabic)) : (isArabic)) ? 'اختار باقة' : 'Pick a package')
                  : ((mutOn(7156) ? (!(isArabic)) : (isArabic)) ? 'ابعت: ${packageDisplayName(picked.name, (mutOn(7157) ? (false) : (true)))}' : 'Send: ${picked.name}')),
            ),
          ),
        ]),
      ),
    );
  }
}

/// One gym package as a radio card: name, sessions, price per session, validity, total.
class GymPackageOption extends StatelessWidget {
  final SessionPackageTemplateModel template;
  final bool selected;
  final bool coachPick;
  final VoidCallback onTap;
  final String keyPrefix;

  const GymPackageOption({
    super.key,
    required this.template,
    required this.selected,
    required this.onTap,
    this.coachPick = false,
    this.keyPrefix = 'package_',
  });

  @override
  Widget build(BuildContext context) {
    final isArabic = _isArabic(context);
    final text = Theme.of(context).textTheme;
    final language = AppLanguage.of(context);
    final perSession = (mutOn(7158) ? (template.sessionCount >= 0) : mutOn(7159) ? (template.sessionCount <= 0) : (template.sessionCount > 0)) ? template.totalPrice / template.sessionCount : 0.0;
    final days = template.validityDays;
    final detail = [
      (mutOn(7160) ? (!(isArabic)) : (isArabic)) ? sessionsAr(template.sessionCount) : '${template.sessionCount} sessions',
      (mutOn(7161) ? (!(isArabic)) : (isArabic))
          ? '${NumberFormatter.formatCurrency(Egp(perSession), language: language)} للحصة'
          : '${NumberFormatter.formatCurrency(Egp(perSession), language: language)} / session',
      if (days != null && (mutOn(7164) ? (days >= 0) : mutOn(7165) ? (days <= 0) : (days > 0))) (mutOn(7166) ? (!(isArabic)) : (isArabic)) ? 'صالحة ${ArabicNoun.days.of(days)}' : 'valid ${(mutOn(7167) ? (days != 1) : (days == 1)) ? '1 day' : '$days days'}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        key: Key('$keyPrefix${template.id}'),
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: (mutOn(7168) ? (!(selected)) : (selected)) ? AppColors.primary : AppColors.grey300, width: (mutOn(7169) ? (!(selected)) : (selected)) ? 2 : 1),
            color: (mutOn(7170) ? (!(selected)) : (selected)) ? AppColors.primary.withValues(alpha: 0.05) : null,
          ),
          child: Row(children: [
            Icon((mutOn(7171) ? (!(selected)) : (selected)) ? Icons.radio_button_checked : Icons.radio_button_off,
                color: (mutOn(7172) ? (!(selected)) : (selected)) ? AppColors.primary : AppColors.grey500),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(
                    child: Text(packageDisplayName(template.name, isArabic),
                        style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                  ),
                  if ((mutOn(7173) ? (!(coachPick)) : (coachPick))) ...[
                    const SizedBox(width: 6),
                    Container(
                      key: const Key('trial_coach_pick'),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: AppColors.accentGold, borderRadius: BorderRadius.circular(999)),
                      child: Text((mutOn(7174) ? (!(isArabic)) : (isArabic)) ? 'اختيار المدرب' : "Coach's pick",
                          style: text.labelSmall?.copyWith(fontWeight: FontWeight.w800)),
                    ),
                  ],
                ]),
                Text(detail, style: text.bodySmall),
              ]),
            ),
            Text(NumberFormatter.formatCurrency(Egp(template.totalPrice), language: language),
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w900, color: AppColors.success)),
          ]),
        ),
      ),
    );
  }
}
