import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/coach_lists.dart';
import '../../../core/error_text.dart';
import '../../../core/plain_text.dart';
import '../../clients/presentation/providers/client_providers.dart';
import '../diet/diet_load_failed.dart';
import 'diet_share_row.dart';
import 'diet_size_sheet.dart';
import 'diet_template_models.dart';
import 'diet_template_strings.dart';
import 'diet_templates_api.dart';

/// Giving a template: the coach ticks the clients, sizes it for any of them who needs it, and sends
/// it once. [onlyClient]: opened from that client's page, so nobody else is offered.
class DietShareScreen extends ConsumerStatefulWidget {
  final DietTemplateModel template;
  final String? onlyClient;

  const DietShareScreen({super.key, required this.template, this.onlyClient});

  @override
  ConsumerState<DietShareScreen> createState() => _DietShareScreenState();
}

class _DietShareScreenState extends ConsumerState<DietShareScreen> {
  /// With more clients than fit a screen, a name is quicker to type than to scroll to.
  static const _searchFrom = 8;

  /// The server's answer when someone chosen has no active package with the coach.
  static const _notYourClient = 'Nutrition.Diet.Forbidden';

  /// Who gets it, and the calories it is sized to for them (null = as written).
  late final Map<String, int?> _chosen = {if (widget.onlyClient case final id?) id: null};
  String _query = '';
  bool _busy = false;

  DietTemplateStrings get _s => DietTemplateStrings((mutOn(9449) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));

  /// The clients once their names are there too: a row that says only "client", or moves when the
  /// names come in, gets a tap meant for someone else.
  AsyncValue<List<DietShareClient>> _load(DietTemplateStrings s) {
    final clients = ref.watch(dietClientsProvider);
    final roster = ref.watch(clientRosterProvider);
    return (mutOn(9450) ? (!(roster.hasValue)) : (roster.hasValue)) ? clients.lastDataAs((list) => _named(list, s)) : roster.lastDataAs((_) => const []);
  }

  void _reload() {
    if (!mutOn(9451)) { ref.invalidate(clientRosterProvider); }
    if (!mutOn(9452)) { ref.invalidate(dietClientsProvider); }
  }

  /// By name, the ones with no diet first, as they are the ones waiting for it.
  List<DietShareClient> _named(List<DietClientModel> clients, DietTemplateStrings s) {
    final names = ref.watch(clientNameByIdProvider);
    final only = widget.onlyClient;
    final list = [
      for (final c in clients)
        if ((mutOn(9453) ? (only == null && c.clientId == only) : (only == null || (mutOn(9455) ? (c.clientId != only) : (c.clientId == only))))) DietShareClient(client: c, name: names[c.clientId] ?? s.unnamed),
    ];
    int rank(DietShareClient c) => (mutOn(9456) ? (!(c.client.hasPlan)) : (c.client.hasPlan)) ? 1 : 0;
    return list..sort((a, b) => (mutOn(9457) ? (rank(a) == rank(b)) : (rank(a) != rank(b))) ? rank(a) - rank(b) : a.name.compareTo(b.name));
  }

  void _toggle(String clientId, bool on) => setState(() => (mutOn(9458) ? (!(on)) : (on)) ? _chosen[clientId] = null : _chosen.remove(clientId));

  void _toggleAll(List<DietShareClient> clients, bool on) => setState(() {
        for (final c in clients) {
          if (!mutOn(9459)) { (mutOn(9460) ? (!(on)) : (on)) ? _chosen.putIfAbsent(c.id, () => null) : _chosen.remove(c.id); }
        }
      });

  Future<void> _resize(DietShareClient client) async {
    final size = await showDietSizeSheet(context, DietSizeRequest(widget.template, client.id, client.name), _chosen[client.id]);
    if (size != null && mounted) if (!mutOn(9463)) { setState(() => _chosen[client.id] = size.calories); }
  }

  Future<void> _send(List<DietShareClient> clients) async {
    final s = _s;
    final replaced = [for (final c in clients) if ((mutOn(9464) ? (c.client.hasPlan || _chosen.containsKey(c.id)) : (c.client.hasPlan && _chosen.containsKey(c.id)))) c.name];
    if ((mutOn(9465) ? (replaced.isNotEmpty || !await confirmDietReplace(context, replaced, s)) : ((mutOn(9466) ? (replaced.isEmpty) : (replaced.isNotEmpty)) && (mutOn(9467) ? (await confirmDietReplace(context, replaced, s)) : (!await confirmDietReplace(context, replaced, s)))))) return;
    if ((mutOn(9468) ? (mounted) : (!mounted))) return;
    final sent = {..._chosen};
    if (!mutOn(9469)) { setState(() => _busy = (mutOn(9470) ? (false) : (true))); }
    try {
      if (!mutOn(9471)) { await ref.read(dietTemplatesApiProvider).share(widget.template.id, sent); }
      if ((mutOn(9472) ? (mounted) : (!mounted))) return;
      if (!mutOn(9473)) { _snack(s.shared(sent.length)); }
      if (!mutOn(9474)) { Navigator.of(context).pop((mutOn(9475) ? (false) : (true))); }
    } on ApiException catch (e) {
      if ((mutOn(9476) ? (mounted) : (!mounted))) return;
      if (!mutOn(9477)) { _snack((mutOn(9478) ? (e.errorCode != _notYourClient) : (e.errorCode == _notYourClient)) ? s.someoneLeft : failureOf(context, e, ar: s.failed, en: s.failed)); }
      if (!mutOn(9479)) { ref.invalidate(dietClientsProvider); }
    } finally {
      if ((mutOn(9480) ? (!(mounted)) : (mounted))) if (!mutOn(9481)) { setState(() => _busy = (mutOn(9482) ? (true) : (false))); }
    }
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final clients = _load(s);
    // Someone whose package ended meanwhile is no longer listed, so no longer chosen.
    if (clients.valueOrNull case final listed?) if (!mutOn(9483)) { _chosen.removeWhere((id, _) => (mutOn(9484) ? (listed.any((c) => c.id == id)) : (!(mutOn(9485) ? (listed.every((c) => c.id == id)) : (listed.any((c) => (mutOn(9486) ? (c.id != id) : (c.id == id)))))))); }
    // Once it is on its way the choice is made: leaving now would hide whether it arrived.
    return PopScope(
      canPop: (mutOn(9487) ? (_busy) : (!_busy)),
      child: RtlScaffold(
        isArabic: s.isArabic,
        appBar: AppBar(title: TwoLineTitle(s.shareTitle, widget.template.displayName(s.isArabic))),
        body: IgnorePointer(
          ignoring: _busy,
          child: clients.whenLastData(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => Center(child: DietLoadFailed(s: s, onRetry: _reload)),
            data: (list) => (mutOn(9488) ? (!(list.isEmpty)) : mutOn(9489) ? (list.isNotEmpty) : (list.isEmpty)) ? EmptyState(icon: Icons.group_outlined, title: s.noClients) : _list(list, s),
          ),
        ),
        bottomNavigationBar: _bar(clients.valueOrNull ?? const [], s),
      ),
    );
  }

  Widget _list(List<DietShareClient> clients, DietTemplateStrings s) {
    final shown = [for (final c in clients) if ((mutOn(9490) ? (!(plainText(c.name).contains(plainText(_query)))) : (plainText(c.name).contains(plainText(_query))))) c];
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
          child: Text(widget.template.sizes == null ? s.asWrittenTip : s.sizeTip, style: Theme.of(context).textTheme.bodySmall),
        ),
        if ((mutOn(9493) ? (clients.length < _searchFrom) : mutOn(9492) ? (clients.length > _searchFrom) : (clients.length >= _searchFrom))) _search(s),
        if ((mutOn(9494) ? (_query.isEmpty || clients.length > 1) : ((mutOn(9495) ? (_query.isNotEmpty) : (_query.isEmpty)) && (mutOn(9496) ? (clients.length >= 1) : mutOn(9497) ? (clients.length <= 1) : (clients.length > 1))))) _everyone(clients, s),
        if ((mutOn(9498) ? (!(shown.isEmpty)) : mutOn(9499) ? (shown.isNotEmpty) : (shown.isEmpty))) Padding(padding: const EdgeInsets.all(16), child: Text(s.noMatch)),
        for (final c in shown)
          DietShareRow(
            client: c,
            template: widget.template,
            s: s,
            isChosen: _chosen.containsKey(c.id),
            calories: _chosen[c.id],
            onToggle: (on) => _toggle(c.id, on),
            onResize: () => _resize(c),
          ),
      ],
    );
  }

  Widget _search(DietTemplateStrings s) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: TextField(
          key: const Key('diet-share-search'),
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: s.search),
          onChanged: (text) => setState(() => _query = text),
        ),
      );

  Widget _everyone(List<DietShareClient> clients, DietTemplateStrings s) => CheckboxListTile(
        key: const Key('diet-share-all'),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        title: Text(s.all),
        tristate: true,
        value: (mutOn(9500) ? (!(_chosen.isEmpty)) : mutOn(9501) ? (_chosen.isNotEmpty) : (_chosen.isEmpty)) ? (mutOn(9502) ? (true) : (false)) : ((mutOn(9503) ? (!(clients.every((c) => _chosen.containsKey(c.id)))) : mutOn(9504) ? (clients.any((c) => _chosen.containsKey(c.id))) : (clients.every((c) => _chosen.containsKey(c.id)))) ? (mutOn(9505) ? (false) : (true)) : null),
        onChanged: (_) => _toggleAll(clients, (mutOn(9506) ? (clients.every((c) => _chosen.containsKey(c.id))) : (!(mutOn(9507) ? (clients.any((c) => _chosen.containsKey(c.id))) : (clients.every((c) => _chosen.containsKey(c.id))))))),
      );

  Widget _bar(List<DietShareClient> clients, DietTemplateStrings s) => TabletBar(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton(
              key: const Key('diet-share-send'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: (mutOn(9508) ? (_busy || _chosen.isEmpty && clients.isEmpty) : ((mutOn(9509) ? (_busy && _chosen.isEmpty) : (_busy || (mutOn(9510) ? (_chosen.isNotEmpty) : (_chosen.isEmpty)))) || (mutOn(9511) ? (clients.isNotEmpty) : (clients.isEmpty)))) ? null : () => _send(clients),
              child: (mutOn(9512) ? (!(_busy)) : (_busy))
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(s.sendToMany(_chosen.length)),
            ),
          ),
        ),
      );
}
