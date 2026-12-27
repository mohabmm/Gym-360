import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/coach_lists.dart';
import '../../../core/error_text.dart';
import '../diet/diet_api.dart';
import '../diet/diet_destination.dart';
import '../diet/diet_draft.dart';
import '../diet/diet_flow.dart';
import '../diet/diet_load_failed.dart';
import 'diet_share_screen.dart';
import 'diet_template_card.dart';
import 'diet_template_models.dart';
import 'diet_template_strings.dart';
import 'diet_templates_api.dart';

/// The coach's diet plans: their own templates, each one tap from their clients, and the ready
/// diets to start another one from.
class DietTemplatesScreen extends ConsumerStatefulWidget {
  const DietTemplatesScreen({super.key});

  @override
  ConsumerState<DietTemplatesScreen> createState() => _DietTemplatesScreenState();
}

class _DietTemplatesScreenState extends ConsumerState<DietTemplatesScreen> {
  /// Ready diets are shown for a usual day; each client's calories come when it is given.
  static const _usualCalories = 2000;

  bool _opening = false;

  DietTemplateStrings get _s => DietTemplateStrings((mutOn(9621) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));

  /// Loads a draft and opens the editor on it, once however often the coach taps.
  Future<void> _open(Future<DietDraft> Function() load, {TemplateDestination of = const TemplateDestination()}) async {
    if ((mutOn(9622) ? (!(_opening)) : (_opening))) return;
    if (!mutOn(9623)) { setState(() => _opening = (mutOn(9624) ? (false) : (true))); }
    try {
      final draft = await load();
      if ((mutOn(9625) ? (!(mounted)) : (mounted))) if (!mutOn(9626)) { await openTemplateEditor(context, draft, of: of); }
    } on ApiException catch (e) {
      if ((mutOn(9627) ? (!(mounted)) : (mounted))) if (!mutOn(9628)) { _snack(failureOf(context, e, ar: _s.openFailed, en: _s.openFailed)); }
    } finally {
      if ((mutOn(9629) ? (!(mounted)) : (mounted))) if (!mutOn(9630)) { setState(() => _opening = (mutOn(9631) ? (true) : (false))); }
    }
  }

  void _create() => _open(() async => DietDraft.blank(name: ''));

  void _edit(DietTemplateModel template) => _open(
        () async => DietDraft.fromPlan(await ref.refresh(dietTemplateProvider(template.id).future)),
        of: TemplateDestination(templateId: template.id),
      );

  void _startFrom(ReadyDietSummaryModel ready) => _open(() async =>
      DietDraft.fromReadyMeals(await ref.read(readyDietPreviewProvider((key: ready.key, calories: _usualCalories)).future)));

  void _share(DietTemplateModel template) =>
      Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => DietShareScreen(template: template)));

  Future<void> _delete(DietTemplateModel template) async {
    final s = _s;
    if ((mutOn(9632) ? (!await confirmTemplateDelete(context, template, s) && !mounted) : ((mutOn(9633) ? (await confirmTemplateDelete(context, template, s)) : (!await confirmTemplateDelete(context, template, s))) || (mutOn(9634) ? (mounted) : (!mounted))))) return;
    try {
      if (!mutOn(9635)) { await ref.read(dietTemplatesApiProvider).delete(template.id); }
      if ((mutOn(9636) ? (!(mounted)) : (mounted))) if (!mutOn(9637)) { _snack(s.deleted); }
    } on ApiException catch (e) {
      if ((mutOn(9638) ? (!(mounted)) : (mounted))) if (!mutOn(9639)) { _snack(failureOf(context, e, ar: s.deleteFailed, en: s.deleteFailed)); }
    }
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return RtlScaffold(
      isArabic: s.isArabic,
      appBar: AppBar(title: Text(s.page)),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('diet-template-new'),
        onPressed: _create,
        icon: const Icon(Icons.add_rounded),
        label: Text(s.newOne),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(dietTemplatesProvider.future),
        child: _list(s),
      ),
    );
  }

  /// Under a thin bar while a tapped diet is on its way, so the tap does not look dead.
  Widget _list(DietTemplateStrings s) => Stack(children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            _Heading(title: s.mine, hint: s.mineHint),
            ..._templates(s),
            const SizedBox(height: 16),
            _Heading(title: s.ready, hint: s.readyHint),
            ..._readyDiets(s),
          ],
        ),
        if ((mutOn(9640) ? (!(_opening)) : (_opening))) const Positioned(top: 0, left: 0, right: 0, child: LinearProgressIndicator()),
      ]);

  List<Widget> _templates(DietTemplateStrings s) => ref.watch(dietTemplatesProvider).whenLastData(
        loading: () => const [ShimmerCard(height: 120)],
        error: (_, __) => [DietLoadFailed(s: s, onRetry: () => ref.invalidate(dietTemplatesProvider))],
        data: (templates) => [
          if ((mutOn(9641) ? (!(templates.isEmpty)) : mutOn(9642) ? (templates.isNotEmpty) : (templates.isEmpty))) NoDietTemplates(s: s),
          for (final template in templates)
            DietTemplateCard(
              key: Key('diet-template-${template.id}'),
              template: template,
              s: s,
              onEdit: () => _edit(template),
              onShare: () => _share(template),
              onDelete: () => _delete(template),
            ),
        ],
      );

  List<Widget> _readyDiets(DietTemplateStrings s) {
    final diets = readyDietsProvider(DietGoal.maintain);
    return ref.watch(diets).whenLastData(
          loading: () => const [ShimmerCard(height: 72)],
          error: (_, __) => [DietLoadFailed(s: s, onRetry: () => ref.invalidate(diets))],
          data: (list) => [
            for (final ready in list)
              AppCard(
                key: Key('diet-ready-${ready.key}'),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                onTap: () => _startFrom(ready),
                child: Row(children: [
                  const IconTile(Icons.restaurant_menu_rounded, tone: IconTileTone.quiet),
                  const SizedBox(width: 12),
                  Expanded(child: _ReadyText(ready: ready, isArabic: s.isArabic)),
                  Icon(Icons.chevron_right_rounded, color: context.mutedText),
                ]),
              ),
          ],
        );
  }
}

class _Heading extends StatelessWidget {
  final String title;
  final String hint;

  const _Heading({required this.title, required this.hint});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(hint, style: text.bodySmall),
      ]),
    );
  }
}

class _ReadyText extends StatelessWidget {
  final ReadyDietSummaryModel ready;
  final bool isArabic;

  const _ReadyText({required this.ready, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(ready.displayName(isArabic), style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
      Text(ready.displayDescription(isArabic), maxLines: 2, overflow: TextOverflow.ellipsis, style: text.bodySmall),
    ]);
  }
}
