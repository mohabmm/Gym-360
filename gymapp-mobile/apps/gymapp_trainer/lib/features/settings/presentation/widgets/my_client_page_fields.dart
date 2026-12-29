import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../data/my_client_page.dart';

/// What the coach typed about themselves. Nothing is saved until the page was read: an empty field
/// would take off what is there.
class MyClientPageForm {
  final bio = TextEditingController();
  final specialities = TextEditingController();
  (String, String)? _saved;

  void fill(CoachPage page) {
    if (_saved != null) return;
    bio.text = page.bio ?? '';
    specialities.text = page.specialities.join('، ');
    _saved = _typed;
  }

  /// Something is typed here that leaving the page would lose.
  bool get hasUnsaved => _saved != null && _saved != _typed;

  (String, String) get _typed => (bio.text.trim(), specialities.text.trim());

  /// Sends what changed; nothing when nothing did.
  Future<void> save(ProviderContainer app) async {
    if (!hasUnsaved) return;
    final typed = _typed;
    await saveMyClientPage(app, bio: typed.$1, specialities: typed.$2);
    _saved = typed;
  }

  void dispose() {
    bio.dispose();
    specialities.dispose();
  }
}

/// "Your page at your clients": a word about the coach and what they are good at. Hidden while the
/// page is not known.
class MyClientPageFields extends ConsumerWidget {
  final MyClientPageForm form;

  const MyClientPageFields({super.key, required this.form});

  static const _longestBio = 300;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(myClientPageProvider).valueOrNull;
    if (page == null) return const SizedBox.shrink();

    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        Text(isArabic ? 'صفحتك عند عملائك' : 'Your page at your clients',
            style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(
          isArabic
              ? 'العميل بيشوفها مع صورتك لما يفتح اسمك، حتى قبل ما يشترك.'
              : 'Clients see it with your photo when they open your name, also before they subscribe.',
          style: text.bodySmall?.copyWith(color: context.mutedText),
        ),
        const SizedBox(height: 12),
        AppTextField(
          label: isArabic ? 'كلمة عنك' : 'About you',
          hint: isArabic ? 'خبرتك، وبتساعد الناس في إيه' : 'Your experience, and what you help people with',
          controller: form.bio,
          maxLines: 3,
          maxLength: _longestBio,
        ),
        const SizedBox(height: 12),
        AppTextField(
          label: isArabic ? 'تخصصاتك' : 'Your specialities',
          hint: isArabic ? 'نزول وزن، تأهيل إصابات' : 'Fat loss, rehab',
          controller: form.specialities,
        ),
      ],
    );
  }
}
