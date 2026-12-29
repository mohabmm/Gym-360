import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_refresh.dart';
import '../../../../core/desk_ui.dart';
import '../../../../core/error_text.dart';
import '../../data/coach_work.dart';
import '../providers/trainers_provider.dart';
import '../widgets/coach_work_card.dart';

/// «ساب الجيم» for a coach: says what happens, and asks who goes on with each client. Also opened for
/// a coach who left before, whose clients still wait for one.
class CoachLeavesScreen extends ConsumerStatefulWidget {
  final UserModel coach;
  final bool hasLeft;

  const CoachLeavesScreen({super.key, required this.coach, this.hasLeft = false});

  @override
  ConsumerState<CoachLeavesScreen> createState() => _CoachLeavesScreenState();
}

class _CoachLeavesScreenState extends ConsumerState<CoachLeavesScreen> {
  String? _everybody;
  final Map<String, String> _own = {};
  bool _busy = false;

  String get _id => widget.coach.id;
  String get _name => '${widget.coach.firstName} ${widget.coach.lastName}'.trim();

  Future<void> _save(ClientsGoTo clients, String done) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final desk = ProviderScope.containerOf(context, listen: false);
    setState(() => _busy = true);
    try {
      await desk.coachLeaves(_id, clients);
      messenger.showSnackBar(SnackBar(content: Text(done)));
      if (mounted) navigator.pop(true);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(staffErrorText(e))));
      // A client was sold sessions with this coach in the meantime.
      desk.invalidate(coachWorkProvider(_id));
    }
    desk
      ..invalidate(trainersProvider)
      ..invalidate(coachesWhoLeftProvider);
    refreshDeskNumbers(desk);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final work = ref.watch(coachWorkProvider(_id));
    final coaches = ref.watch(trainersProvider);
    return Scaffold(
      appBar: AppBar(title: Text(widget.hasLeft ? (isArabic ? 'عملاء من غير مدرب' : 'Clients without a coach') : (isArabic ? 'ساب الجيم' : 'Left the gym'))),
      body: TabletBody(
        child: work.hasValue && coaches.hasValue
            ? _form(work.requireValue.clients, _others(coaches.requireValue), isArabic)
            : work.hasError || coaches.hasError
                ? AppErrorWidget(
                    message: isArabic ? 'ماقدرناش نحمّل العملاء' : 'Could not load the clients',
                    onRetry: () => ref
                      ..invalidate(coachWorkProvider(_id))
                      ..invalidate(trainersProvider),
                  )
                : const Center(child: CircularProgressIndicator()),
      ),
    );
  }

  List<UserModel> _others(List<UserModel> coaches) =>
      coaches.where((c) => c.id != _id && c.status?.toLowerCase() != 'pending').toList();

  Widget _form(List<CoachClient> clients, List<UserModel> others, bool isArabic) {
    String t(String arabic, String english) => isArabic ? arabic : english;
    final plan = ClientsGoTo(everybody: _everybody, own: _own, mayWait: others.isEmpty);
    final mustPick = clients.isNotEmpty && others.isNotEmpty;
    final nothingToDo = widget.hasLeft && others.isEmpty;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(coachTitle(_name, isArabic: isArabic), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      if (!widget.hasLeft) Text(_whatHappens(isArabic)),
      if (clients.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text(_whatIsLeft(clients, others, isArabic)),
      ],
      if (mustPick) ...[
        const SizedBox(height: 16),
        _CoachPicker(
          key: const ValueKey('everybody-goes-to'),
          label: t('مين هيكمل معاهم؟', 'Who goes on with them?'),
          coaches: others,
          value: _everybody,
          onPicked: (id) => setState(() => _everybody = id),
        ),
        const SizedBox(height: 8),
        for (final client in clients) _line(client, others, isArabic),
      ],
      const SizedBox(height: 24),
      if (!nothingToDo)
        AppButton(
          key: const ValueKey('coach-leaves'),
          text: widget.hasLeft ? t('انقل العملاء', 'Hand them over') : t('ساب الجيم', 'Left the gym'),
          backgroundColor: widget.hasLeft ? null : AppColors.error,
          isLoading: _busy,
          onPressed: _busy || !plan.covers(clients) ? null : () => _save(plan, _done(clients, isArabic)),
        ),
    ]);
  }

  Widget _line(CoachClient client, List<UserModel> others, bool isArabic) => AppCard(
        margin: const EdgeInsets.only(top: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(client.name, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          Text(clientSessionsLeft(client, isArabic: isArabic)),
          const SizedBox(height: 8),
          _CoachPicker(
            key: ValueKey('client-goes-to-${client.memberId}'),
            label: isArabic ? 'هيكمل مع' : 'Goes on with',
            coaches: others,
            value: _own[client.memberId] ?? _everybody,
            onPicked: (id) => setState(() => _own[client.memberId] = id),
          ),
        ]),
      );

  String _whatHappens(bool isArabic) => isArabic
      ? 'مش هيقدر يدخل على الجيم ده من دلوقتي، ولو فاتح التطبيق هيخرج منه. اسمه هيفضل على الحصص اللي عملها، ويقدر يشتغل مع جيم تاني. ولو رجع، ضيفه تاني بنفس رقمه.'
      : 'They cannot open this gym from now on, and an open app signs out. Their name stays on the sessions they gave, and another gym can add them. If they come back, add them again with the same phone.';

  String _whatIsLeft(List<CoachClient> clients, List<UserModel> others, bool isArabic) {
    final total = clients.fold(0, (sum, c) => sum + c.sessionsLeft);
    final who = clientsText(clients.length, isArabic: isArabic);
    final left = sessionsText(total, isArabic: isArabic);
    if (others.isEmpty) {
      return isArabic
          ? 'معاه $who، وباقي لهم $left. مفيش مدرب تاني في الجيم دلوقتي، فالحصص هتفضل محفوظة لحد ما تضيف مدرب وتنقلهم له من صفحة المدربين.'
          : 'They have $who with $left left. The gym has no other coach now, so the sessions are kept until you add one and hand them over from the Trainers page.';
    }
    return isArabic
        ? 'معاه $who، وباقي لهم $left. دي مش بيعة جديدة: الفلوس وعدد الحصص زي ما هي، وكل عميل هيوصله إشعار باسم المدرب الجديد.'
        : 'They have $who with $left left. This is not a new sale: money and sessions stay as they are, and each client is told who the new coach is.';
  }

  String _done(List<CoachClient> clients, bool isArabic) {
    final name = coachTitle(_name, isArabic: isArabic);
    if (widget.hasLeft) return isArabic ? 'العملاء اتنقلوا بحصصهم.' : 'The clients were handed over with their sessions.';
    return isArabic ? '$name مابقاش في الجيم.' : '$name is no longer in the gym.';
  }
}

class _CoachPicker extends StatelessWidget {
  final String label;
  final List<UserModel> coaches;
  final String? value;
  final ValueChanged<String> onPicked;

  const _CoachPicker({super.key, required this.label, required this.coaches, required this.value, required this.onPicked});

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        // The field keeps its own value: picked for everybody, it changes in each line too.
        key: ValueKey(value),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final c in coaches)
            DropdownMenuItem(value: c.id, child: Text('${c.firstName} ${c.lastName}'.trim(), overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (id) => id == null ? null : onPicked(id),
      );
}
