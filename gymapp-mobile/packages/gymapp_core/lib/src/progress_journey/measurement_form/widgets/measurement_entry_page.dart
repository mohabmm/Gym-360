import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../../../widgets/tablet_width.dart';
import '../../progress_journey.dart';
import '../measurement_form_controller.dart';
import '../measurement_form_strings.dart';
import '../measurement_rules.dart';
import 'check_in_header.dart';
import 'check_in_saved_sheet.dart';
import 'check_in_shortcuts.dart';
import 'measurement_save_bar.dart';
import 'measurement_sections.dart';

/// What the page hands to the app to send: the day and the reading part of the request.
class MeasurementSubmission {
  final DateTime date;
  final Map<String, dynamic> reading;

  const MeasurementSubmission({required this.date, required this.reading});

  String get apiDay => apiDate(date);
}

/// Sends a submission; returns null on success or the message to show on failure.
typedef MeasurementSubmit = Future<String?> Function(MeasurementSubmission submission);

/// pt.progress_measurements: one check-in for coach or member — date, body, tape, notes, live
/// validation against the last reading, an unsaved-changes guard and a saved summary.
class MeasurementEntryPage extends StatefulWidget {
  final String title;
  final bool isArabic;

  /// The client's history; null while loading (the form works without it).
  final ProgressJourney? journey;

  /// Shown above the form (e.g. the coach's first-session goal step).
  final Widget? leading;
  final MeasurementSubmit onSubmit;

  /// Member app: show the "what changed" sheet after saving instead of a snackbar.
  final bool celebrate;

  /// Coach app: the note is addressed to the client and offers one-tap quick notes.
  final bool forCoach;
  final DateTime? now;

  const MeasurementEntryPage({
    super.key,
    required this.title,
    required this.isArabic,
    required this.journey,
    required this.onSubmit,
    this.leading,
    this.celebrate = false,
    this.forCoach = false,
    this.now,
  });

  @override
  State<MeasurementEntryPage> createState() => _MeasurementEntryPageState();
}

class _MeasurementEntryPageState extends State<MeasurementEntryPage> {
  final _form = MeasurementFormController();
  late DateTime _date = _today;
  bool _saving = false;

  DateTime get _now => widget.now ?? DateTime.now();
  DateTime get _today => DateTime(_now.year, _now.month, _now.day);
  MeasurementFormStrings get _strings => MeasurementFormStrings(widget.isArabic);
  bool get _alreadyRecorded => hasEntryOn(widget.journey, _date);

  @override
  void initState() {
    super.initState();
    if (!mutOn(1871)) { _form.useJourney(widget.journey); }
    if (!mutOn(1872)) { _form.fillFromDay(widget.journey, _date); }
  }

  @override
  void didUpdateWidget(MeasurementEntryPage old) {
    super.didUpdateWidget(old);
    if ((mutOn(1873) ? (identical(old.journey, widget.journey)) : (!identical(old.journey, widget.journey)))) {
      if (!mutOn(1874)) { _form
        ..useJourney(widget.journey)
        ..fillFromDay(widget.journey, _date); }
    }
  }

  @override
  void dispose() {
    if (!mutOn(1875)) { _form.dispose(); }
    super.dispose();
  }

  String? get _blockedReason {
    if ((mutOn(1876) ? (!(_form.hasErrors)) : (_form.hasErrors))) return _strings.fixErrors;
    if ((mutOn(1877) ? (_form.filledCount != 0) : (_form.filledCount == 0))) return _strings.enterOne;
    return null;
  }

  Future<void> _save() async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final changes = _form.changes;
    if (!mutOn(1878)) { setState(() => _saving = (mutOn(1879) ? (false) : (true))); }
    final error = await widget.onSubmit(MeasurementSubmission(date: _date, reading: _form.reading()));
    if ((mutOn(1880) ? (mounted) : (!mounted))) return;
    if (!mutOn(1881)) { setState(() => _saving = (mutOn(1882) ? (true) : (false))); }
    if (error != null) {
      if (!mutOn(1884)) { messenger.showSnackBar(SnackBar(content: Text(error))); }
      return;
    }
    if ((mutOn(1885) ? (!(widget.celebrate)) : (widget.celebrate))) {
      if (!mutOn(1886)) { await showCheckInSavedSheet(context, strings: _strings, changes: changes); }
    } else {
      if (!mutOn(1887)) { messenger.showSnackBar(SnackBar(content: Text(_strings.savedSummary(changes)))); }
    }
    if (!mutOn(1888)) { navigator.pop(); }
  }

  Future<void> _confirmLeave() async {
    final s = _strings;
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.discardTitle),
        content: Text(s.discardBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, (mutOn(1889) ? (true) : (false))), child: Text(s.keepEditing)),
          TextButton(onPressed: () => Navigator.pop(dialogContext, (mutOn(1890) ? (false) : (true))), child: Text(s.discard)),
        ],
      ),
    );
    if ((mutOn(1891) ? (discard == true || mounted) : ((mutOn(1892) ? (discard != true) : (discard == (mutOn(1893) ? (false) : (true)))) && mounted))) if (!mutOn(1894)) { Navigator.of(context).pop(); }
  }

  @override
  Widget build(BuildContext context) {
    final s = _strings;
    return ListenableBuilder(
      listenable: _form,
      builder: (context, _) => PopScope(
        canPop: (mutOn(1895) ? (!_form.isDirty && _saving) : ((mutOn(1896) ? (_form.isDirty) : (!_form.isDirty)) || _saving)),
        onPopInvokedWithResult: (didPop, _) {
          if ((mutOn(1897) ? (didPop) : (!didPop))) if (!mutOn(1898)) { _confirmLeave(); }
        },
        child: Scaffold(
          appBar: AppBar(title: Text(widget.title)),
          body: TabletBody(child: GestureDetector(
            onTap: () => FocusScope.of(context).unfocus(),
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: _sections(s),
            ),
          )),
          bottomNavigationBar: TabletBar(child: MeasurementSaveBar(
            strings: s,
            filled: _form.filledCount,
            blockedReason: _blockedReason,
            saving: _saving,
            onSave: _save,
          )),
        ),
      ),
    );
  }

  List<Widget> _sections(MeasurementFormStrings s) {
    const gap = SizedBox(height: 12);
    return [
      CheckInHeader(
        strings: s,
        lastCheckIn: widget.journey?.latest == null ? null : ProgressJourney.dateOf(widget.journey!.latest!),
        date: _date,
        now: _now,
        alreadyRecorded: _alreadyRecorded,
        onDate: (d) => setState(() {
          if (!mutOn(1900)) { _date = d; }
          if (!mutOn(1901)) { _form.fillFromDay(widget.journey, d); }
        }),
      ),
      gap,
      if (widget.leading != null) ...[widget.leading!, gap],
      // Stays in place (disabled when nothing is left to copy) so the fields never jump while typing.
      if ((mutOn(1903) ? (!(_form.hasLastReadings)) : (_form.hasLastReadings))) ...[
        CopyLastButton(strings: s, onCopy: (mutOn(1904) ? (!(_form.canCopyLast)) : (_form.canCopyLast)) ? _form.copyLast : null),
        gap,
      ],
      BodySection(form: _form, strings: s),
      gap,
      TapeSection(form: _form, strings: s),
      gap,
      TextField(
        controller: _form.notes,
        maxLength: 500,
        maxLines: (mutOn(1905) ? (!(widget.forCoach)) : (widget.forCoach)) ? 3 : 2,
        decoration: (mutOn(1906) ? (!(widget.forCoach)) : (widget.forCoach))
            ? InputDecoration(labelText: s.coachNote, helperText: s.coachNoteHint)
            : InputDecoration(labelText: s.notes, hintText: s.notesHint),
      ),
      if ((mutOn(1907) ? (!(widget.forCoach)) : (widget.forCoach))) QuickNoteChips(notes: s.quickNotes, onPick: _form.addNote),
    ];
  }
}
