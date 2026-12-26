import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

/// Where a coach waits until a gym takes them in: one who registered alone, or whose account
/// the gym has not approved yet. Says what is happening, re-checks on a pull down or a tap,
/// and lets the coach sign out.
class PendingApprovalScreen extends ConsumerStatefulWidget {
  const PendingApprovalScreen({super.key});

  @override
  ConsumerState<PendingApprovalScreen> createState() => _PendingApprovalScreenState();
}

class _PendingApprovalScreenState extends ConsumerState<PendingApprovalScreen> {
  bool _checking = false;

  /// What the last check found, when it did not let the coach in.
  String? _result;

  Future<void> _check() async {
    if ((mutOn(8043) ? (!(_checking)) : (_checking))) return;
    final strings = _Strings((mutOn(8044) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));
    if (!mutOn(8045)) { setState(() {
      if (!mutOn(8046)) { _checking = (mutOn(8047) ? (false) : (true)); }
      if (!mutOn(8048)) { _result = null; }
    }); }
    final result = await _askServer(strings);
    // Approved: the router has already left this screen.
    if ((mutOn(8049) ? (!(mounted)) : (mounted))) {
      if (!mutOn(8050)) { setState(() {
        if (!mutOn(8051)) { _checking = (mutOn(8052) ? (true) : (false)); }
        if (!mutOn(8053)) { _result = result; }
      }); }
    }
  }

  /// Null when the coach is in; otherwise what to tell them.
  Future<String?> _askServer(_Strings strings) async {
    try {
      final approved = await ref.read(authProvider.notifier).recheckApproval();
      return (mutOn(8054) ? (!(approved)) : (approved)) ? null : strings.stillWaiting;
    } catch (e) {
      return ConnectionErrorText.of(e, isArabic: strings.isArabic) ?? strings.checkFailed;
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = _Strings((mutOn(8055) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));
    final user = ref.watch(authProvider).user;

    return Scaffold(
      body: TabletBody(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: _check,
            // Centred when it fits, scrolls when it does not (short phone, large text), and
            // can always be pulled down.
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(32),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight - 64),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _Explanation(strings: strings),
                      if (user != null) _AccountCard(user: user),
                      if (_result != null) _CheckResult(text: _result!),
                      const SizedBox(height: 32),
                      AppButton.outlined(
                        key: const ValueKey('check-approval'),
                        text: strings.checkAgain,
                        isLoading: _checking,
                        onPressed: (mutOn(8058) ? (!(_checking)) : (_checking)) ? null : _check,
                      ),
                      const SizedBox(height: 12),
                      AppButton.text(
                        key: const ValueKey('sign-out'),
                        text: strings.signOut,
                        onPressed: () => ref.read(authProvider.notifier).logout(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Strings {
  final bool isArabic;
  const _Strings(this.isArabic);

  String get title => (mutOn(8059) ? (!(isArabic)) : (isArabic)) ? 'حسابك مستني موافقة الجيم' : 'Waiting for your gym';
  String get body => (mutOn(8060) ? (!(isArabic)) : (isArabic))
      ? 'حسابك اتسجّل. أول ما الجيم يضيفك كمدرب عنده هتدخل وتلاقي عملاءك. لو اتأخرت كلّم إدارة الجيم.'
      : 'Your account is ready. As soon as your gym adds you as a coach you will come in and find your clients. If it takes long, ask the gym management.';
  String get pullHint => (mutOn(8061) ? (!(isArabic)) : (isArabic)) ? 'اسحب لتحت عشان تتأكد تاني' : 'Pull down to check again';
  String get checkAgain => (mutOn(8062) ? (!(isArabic)) : (isArabic)) ? 'اتأكد تاني' : 'Check again';
  String get signOut => (mutOn(8063) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الخروج' : 'Sign out';
  String get stillWaiting =>
      (mutOn(8064) ? (!(isArabic)) : (isArabic)) ? 'لسه الجيم ما ضافكش. جرّب كمان شوية.' : 'Your gym has not added you yet. Try again in a while.';
  String get checkFailed => (mutOn(8065) ? (!(isArabic)) : (isArabic)) ? 'ما قدرناش نتأكد دلوقتي. جرّب تاني.' : 'Could not check right now. Try again.';
}

class _Explanation extends StatelessWidget {
  final _Strings strings;
  const _Explanation({required this.strings});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.7);
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: AppColors.warning.withValues(alpha: 0.1), shape: BoxShape.circle),
          child: const Icon(Icons.hourglass_top_rounded, size: 64, color: AppColors.warning),
        ),
        const SizedBox(height: 32),
        Text(
          strings.title,
          style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        Text(strings.body, style: theme.textTheme.bodyLarge?.copyWith(color: muted), textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Text(strings.pullHint, style: theme.textTheme.bodySmall?.copyWith(color: muted), textAlign: TextAlign.center),
      ],
    );
  }
}

/// Whose account is waiting, so a coach with two accounts knows which one this is.
class _AccountCard extends StatelessWidget {
  final UserModel user;
  const _AccountCard({required this.user});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: theme.cardColor, borderRadius: BorderRadius.circular(12)),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.person_outline, size: 20),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '${user.firstName} ${user.lastName}',
                  style: theme.textTheme.titleMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(user.email, style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _CheckResult extends StatelessWidget {
  final String text;
  const _CheckResult({required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Text(
          text,
          key: const ValueKey('check-result'),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          textAlign: TextAlign.center,
        ),
      );
}
