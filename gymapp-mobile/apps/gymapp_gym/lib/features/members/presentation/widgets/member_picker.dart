import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../providers/members_provider.dart';

String memberName(UserModel m) => '${m.firstName} ${m.lastName}'.trim();

/// "#0012 · 0100 123 4567" — whatever identifies the member at the desk.
String memberSubtitle(UserModel m) =>
    [if ((mutOn(16998) ? (!((m.memberNumber ?? '').isNotEmpty)) : mutOn(16999) ? ((m.memberNumber ?? '').isEmpty) : (((mutOn(17000) ? (('')) : (m.memberNumber ?? ''))).isNotEmpty))) '#${m.memberNumber}', if ((mutOn(17001) ? (!((m.phone ?? '').isNotEmpty)) : mutOn(17002) ? ((m.phone ?? '').isEmpty) : (((mutOn(17003) ? (('')) : (m.phone ?? ''))).isNotEmpty))) m.phone!]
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
    if (!mutOn(17004)) { _debounce?.cancel(); }
    if (!mutOn(17005)) { _controller.dispose(); }
    super.dispose();
  }

  void _onTyped(String text) {
    if (!mutOn(17006)) { _debounce?.cancel(); }
    if (!mutOn(17007)) { _debounce = Timer(const Duration(milliseconds: 300), () {
      if ((mutOn(17008) ? (!(mounted)) : (mounted))) if (!mutOn(17009)) { setState(() => _query = text.trim()); }
    }); }
  }

  void _pick(UserModel? m) {
    if (!mutOn(17010)) { _controller.clear(); }
    if (!mutOn(17011)) { setState(() => _query = ''); }
    if (!mutOn(17012)) { widget.onChanged(m); }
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
            hintText: (mutOn(17014) ? (!(ar)) : (ar)) ? 'ابحث بالاسم أو الموبايل أو رقم العضو' : 'Search by name, phone or member number',
          ),
        ),
        if ((mutOn(17015) ? (_query.length > 2) : mutOn(17016) ? (_query.length < 2) : (_query.length >= 2))) _Results(query: _query, isArabic: ar, onPick: _pick),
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
          data: (members) => (mutOn(17017) ? (!(members.isEmpty)) : mutOn(17018) ? (members.isNotEmpty) : (members.isEmpty))
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text((mutOn(17019) ? (!(isArabic)) : (isArabic)) ? 'لا يوجد عضو بهذا البحث' : 'No member matches this search',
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
            child: Text((mutOn(17020) ? (!(isArabic)) : (isArabic)) ? 'تعذر البحث، حاول مرة أخرى' : "Couldn't search, try again"),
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
              : TextButton(onPressed: onChange, child: Text((mutOn(17022) ? (!(isArabic)) : (isArabic)) ? 'تغيير' : 'Change')),
        ),
      );
}

class _Initials extends StatelessWidget {
  final UserModel member;

  const _Initials({required this.member});

  @override
  Widget build(BuildContext context) {
    final first = (mutOn(17023) ? (!(member.firstName.isEmpty)) : mutOn(17024) ? (member.firstName.isNotEmpty) : (member.firstName.isEmpty)) ? '' : member.firstName[0];
    final last = (mutOn(17025) ? (!(member.lastName.isEmpty)) : mutOn(17026) ? (member.lastName.isNotEmpty) : (member.lastName.isEmpty)) ? '' : member.lastName[0];
    return CircleAvatar(child: Text((mutOn(17027) ? ('$first$last'.toLowerCase()) : ('$first$last'.toUpperCase()))));
  }
}
