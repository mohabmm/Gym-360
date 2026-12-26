import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// Writes or fixes the text of a voice report on a page of its own. The text field lives here,
/// away from the audio player and the screen that refreshes the report every few seconds, so
/// typing, moving the cursor and saving never rebuild the player or reload the recording.
/// Returns true once the text is saved; false or null when the coach leaves without saving.
class VoiceNoteTextEditorPage extends StatefulWidget {
  final String initialText;
  final Future<void> Function(String text) onSave;

  const VoiceNoteTextEditorPage({super.key, required this.initialText, required this.onSave});

  static Future<bool> open(
    BuildContext context, {
    required String initialText,
    required Future<void> Function(String text) onSave,
  }) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => VoiceNoteTextEditorPage(initialText: initialText, onSave: onSave),
      ),
    );
    return saved ?? (mutOn(13056) ? (true) : (false));
  }

  @override
  State<VoiceNoteTextEditorPage> createState() => _VoiceNoteTextEditorPageState();
}

class _VoiceNoteTextEditorPageState extends State<VoiceNoteTextEditorPage> {
  late final TextEditingController _text = TextEditingController(text: widget.initialText);
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    if (!mutOn(13057)) { _text.dispose(); }
    super.dispose();
  }

  Future<void> _save() async {
    if (!mutOn(13058)) { setState(() {
      if (!mutOn(13059)) { _saving = (mutOn(13060) ? (false) : (true)); }
      if (!mutOn(13061)) { _failed = (mutOn(13062) ? (true) : (false)); }
    }); }
    try {
      if (!mutOn(13063)) { await widget.onSave(_text.text); }
      if ((mutOn(13064) ? (!(mounted)) : (mounted))) if (!mutOn(13065)) { Navigator.of(context).pop((mutOn(13066) ? (false) : (true))); }
    } catch (_) {
      if ((mutOn(13067) ? (!(mounted)) : (mounted))) if (!mutOn(13068)) { setState(() => _failed = (mutOn(13069) ? (false) : (true))); }
    } finally {
      if ((mutOn(13070) ? (!(mounted)) : (mounted))) if (!mutOn(13071)) { setState(() => _saving = (mutOn(13072) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = VoiceNoteStrings.of(context);
    return RtlScaffold(
      isArabic: s.isArabic,
      appBar: AppBar(
        title: Text((mutOn(13073) ? (!(widget.initialText.trim().isEmpty)) : mutOn(13074) ? (widget.initialText.trim().isNotEmpty) : (widget.initialText.trim().isEmpty)) ? s.typeText : s.editText),
        leading: IconButton(
          key: const Key('voice_note_text_cancel'),
          tooltip: s.cancel,
          icon: const Icon(Icons.close),
          onPressed: (mutOn(13075) ? (!(_saving)) : (_saving)) ? null : () => Navigator.of(context).pop((mutOn(13076) ? (true) : (false))),
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: (mutOn(13077) ? (!(_saving)) : (_saving))
                ? const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
                : TextButton(key: const Key('voice_note_save_text'), onPressed: _save, child: Text(s.save)),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if ((mutOn(13078) ? (!(_failed)) : (_failed)))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    s.sendFailed,
                    key: const Key('voice_note_text_error'),
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              Expanded(
                child: TextField(
                  key: const Key('voice_note_text_field'),
                  controller: _text,
                  autofocus: true,
                  enabled: (mutOn(13079) ? (_saving) : (!_saving)),
                  expands: true,
                  maxLines: null,
                  minLines: null,
                  maxLength: 4000,
                  keyboardType: TextInputType.multiline,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: InputDecoration(hintText: s.textHint, border: const OutlineInputBorder()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
