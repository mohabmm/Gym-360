import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../../core/session_status.dart';
import '../../../../core/session_type_l10n.dart';
import '../providers/client_providers.dart';
import 'client_session_sheet.dart';
import 'session_status_look.dart';

/// The session a tapped notice is about: opened once, not again when the coach comes back to the tab.
class SessionToOpen {
  String? _id;

  SessionToOpen(this._id);

  SessionModel? takeFrom(List<SessionModel> sessions) {
    final found = sessions.where((s) => s.id == _id).firstOrNull;
    if (found != null) _id = null;
    return found;
  }
}

/// The client's sessions, the ones booked ahead first; a tap opens one.
class ClientSessionsTab extends StatefulWidget {
  final ClientDetailData data;
  final bool isArabic;
  final SessionToOpen toOpen;

  const ClientSessionsTab({super.key, required this.data, required this.isArabic, required this.toOpen});

  @override
  State<ClientSessionsTab> createState() => _ClientSessionsTabState();
}

class _ClientSessionsTabState extends State<ClientSessionsTab> {
  bool get isArabic => widget.isArabic;

  @override
  void initState() {
    super.initState();
    final session = widget.toOpen.takeFrom(widget.data.sessions);
    if (session == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showClientSessionSheet(context, session);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.data.sessions.isEmpty) {
      return EmptyState(
        icon: Icons.event_outlined,
        title: isArabic ? 'لا توجد حصص بعد' : 'No sessions yet',
      );
    }
    final now = DateTime.now();
    final newestFirst = [...widget.data.sessions]..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
    final upcoming = newestFirst.where((s) => s.scheduledAt.isAfter(now)).toList().reversed.toList();
    final past = newestFirst.where((s) => !s.scheduledAt.isAfter(now)).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ..._section(context, isArabic ? 'القادمة' : 'Upcoming', upcoming),
        if (upcoming.isNotEmpty) const SizedBox(height: 16),
        ..._section(context, isArabic ? 'السابقة' : 'Past', past),
      ],
    );
  }

  List<Widget> _section(BuildContext context, String title, List<SessionModel> sessions) => [
        if (sessions.isNotEmpty) ...[
          Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          for (final session in sessions) _SessionRow(session: session, isArabic: isArabic),
        ],
      ];
}

class _SessionRow extends StatelessWidget {
  final SessionModel session;
  final bool isArabic;

  const _SessionRow({required this.session, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final look = sessionStatusLook(shownStatusOf(session));
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: () => showClientSessionSheet(context, session),
        leading: CircleAvatar(
          backgroundColor: look.color.withValues(alpha: 0.1),
          child: Icon(look.icon, color: look.color),
        ),
        title: Text(
          DateFormat('dd/MM/yyyy hh:mm a', isArabic ? 'ar' : 'en').format(session.scheduledAt),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${session.durationMinutes} ${isArabic ? "دقيقة" : "min"} • ${sessionTypeLabel(session.sessionType, isArabic)}'),
            if (session.takenBack case final back?) TakenBackNote(back),
            SessionAnswerView(exertion: session.memberExertion, note: session.memberNote),
          ],
        ),
        trailing: Text(
          isArabic ? look.ar : look.en,
          style: TextStyle(color: look.color, fontWeight: FontWeight.w600, fontSize: 12),
        ),
      ),
    );
  }
}
