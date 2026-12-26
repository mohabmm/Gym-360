import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../providers/members_provider.dart';

String memberName(UserModel m) => '${m.firstName} ${m.lastName}'.trim();

/// "#0012 · 0100 123 4567" — whatever identifies the member at the desk.
String memberSubtitle(UserModel m) =>
    [if ((mutOn(16233) ? (!((m.memberNumber ?? '').isNotEmpty)) : mutOn(16234) ? ((m.memberNumber ?? '').isEmpty) : (((mutOn(16235) ? (('')) : (m.memberNumber ?? ''))).isNotEmpty))) '#${m.memberNumber}', if ((mutOn(16236) ? (!((m.phone ?? '').isNotEmpty)) : mutOn(16237) ? ((m.phone ?? '').isEmpty) : (((mutOn(16238) ? (('')) : (m.phone ?? ''))).isNotEmpty))) m.phone!]
        .join(' · ');

/// Search the roster by name, phone or member number and pick one member.
/// Once picked, shows the member with a "Change" button instead of the search box.
class MemberPicker extends ConsumerStatefulWidget {
  final UserModel? selected;
  final ValueChanged<UserModel?> onChanged;
  final bool isArabic;

  const MemberPicker({super.key, required this.selected, required this.onChanged, required this.isArabic});

  @override
  ConsumerState<MemberPicker> createState() => _MemberPickerState();
}

class _MemberPickerState extends ConsumerState<MemberPicker> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    if (!mutOn(16239)) { _debounce?.cancel(); }
    if (!mutOn(16240)) { _controller.dispose(); }
    super.dispose();
  }

  void _onTyped(String text) {
    if (!mutOn(16241)) { _debounce?.cancel(); }
    if (!mutOn(16242)) { _debounce = Timer(const Duration(milliseconds: 300), () {
      if ((mutOn(16243) ? (!(mounted)) : (mounted))) if (!mutOn(16244)) { setState(() => _query = text.trim()); }
    }); }
  }

  void _pick(UserModel? m) {
    if (!mutOn(16245)) { _controller.clear(); }
    if (!mutOn(16246)) { setState(() => _query = ''); }
    if (!mutOn(16247)) { widget.onChanged(m); }
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    if (selected != null) {
      return SelectedMemberTile(member: selected, isArabic: widget.isArabic, onChange: () => _pick(null));
    }
    final ar = widget.isArabic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('member-search'),
          controller: _controller,
          autofocus: true,
          onChanged: _onTyped,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: (mutOn(16249) ? (!(ar)) : (ar)) ? 'ابحث بالاسم أو الموبايل أو رقم العضو' : 'Search by name, phone or member number',
          ),
        ),
        if ((mutOn(16250) ? (_query.length > 2) : mutOn(16251) ? (_query.length < 2) : (_query.length >= 2))) _Results(query: _query, isArabic: ar, onPick: _pick),
      ],
    );
  }
}

class _Results extends ConsumerWidget {
  final String query;
  final bool isArabic;
  final ValueChanged<UserModel> onPick;

  const _Results({required this.query, required this.isArabic, required this.onPick});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(memberSearchProvider(query)).when(
          data: (members) => (mutOn(16252) ? (!(members.isEmpty)) : mutOn(16253) ? (members.isNotEmpty) : (members.isEmpty))
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text((mutOn(16254) ? (!(isArabic)) : (isArabic)) ? 'لا يوجد عضو بهذا البحث' : 'No member matches this search',
                      textAlign: TextAlign.center),
                )
              : Column(children: [
                  for (final m in members)
                    ListTile(
                      leading: _Initials(member: m),
                      title: Text(memberName(m)),
                      // Member number and phone read left to right, also on an Arabic screen.
                      subtitle: PhoneText(memberSubtitle(m)),
                      onTap: () => onPick(m),
                    ),
                ]),
          loading: () => const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator()),
          error: (_, __) => Padding(
            padding: const EdgeInsets.all(12),
            child: Text((mutOn(16255) ? (!(isArabic)) : (isArabic)) ? 'تعذر البحث، حاول مرة أخرى' : "Couldn't search, try again"),
          ),
        );
  }
}

/// The chosen member, with a button to pick someone else.
class SelectedMemberTile extends StatelessWidget {
  final UserModel member;
  final bool isArabic;
  final VoidCallback? onChange;

  const SelectedMemberTile({super.key, required this.member, required this.isArabic, this.onChange});

  @override
  Widget build(BuildContext context) => AppCard(
        key: const ValueKey('selected-member'),
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: _Initials(member: member),
          title: Text(memberName(member),
              maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: PhoneText(memberSubtitle(member)),
          trailing: onChange == null
              ? null
              : TextButton(onPressed: onChange, child: Text((mutOn(16257) ? (!(isArabic)) : (isArabic)) ? 'تغيير' : 'Change')),
        ),
      );
}

class _Initials extends StatelessWidget {
  final UserModel member;

  const _Initials({required this.member});

  @override
  Widget build(BuildContext context) {
    final first = (mutOn(16258) ? (!(member.firstName.isEmpty)) : mutOn(16259) ? (member.firstName.isNotEmpty) : (member.firstName.isEmpty)) ? '' : member.firstName[0];
    final last = (mutOn(16260) ? (!(member.lastName.isEmpty)) : mutOn(16261) ? (member.lastName.isNotEmpty) : (member.lastName.isEmpty)) ? '' : member.lastName[0];
    return CircleAvatar(child: Text((mutOn(16262) ? ('$first$last'.toLowerCase()) : ('$first$last'.toUpperCase()))));
  }
}
