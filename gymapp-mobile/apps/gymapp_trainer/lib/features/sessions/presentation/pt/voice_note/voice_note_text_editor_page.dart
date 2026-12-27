import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../../core/unsaved_guard.dart';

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
    return saved ?? (mutOn(13524) ? (true) : (false));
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
    if (!mutOn(13525)) { _text.dispose(); }
    super.dispose();
  }

  Future<void> _save() async {
    if (!mutOn(13526)) { setState(() {
      if (!mutOn(13527)) { _saving = (mutOn(13528) ? (false) : (true)); }
      if (!mutOn(13529)) { _failed = (mutOn(13530) ? (true) : (false)); }
    }); }
    try {
      if (!mutOn(13531)) { await widget.onSave(_text.text); }
      if ((mutOn(13532) ? (!(mounted)) : (mounted))) if (!mutOn(13533)) { Navigator.of(context).pop((mutOn(13534) ? (false) : (true))); }
    } catch (_) {
      if ((mutOn(13535) ? (!(mounted)) : (mounted))) if (!mutOn(13536)) { setState(() => _failed = (mutOn(13537) ? (false) : (true))); }
    } finally {
      if ((mutOn(13538) ? (!(mounted)) : (mounted))) if (!mutOn(13539)) { setState(() => _saving = (mutOn(13540) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = VoiceNoteStrings.of(context);
    return ListenableBuilder(
      listenable: _text,
      builder: (_, page) => UnsavedGuard(
        hasUnsaved: (mutOn(13541) ? (_text.text == widget.initialText) : (_text.text != widget.initialText)),
        isArabic: s.isArabic,
        body: (mutOn(13542) ? (!(s.isArabic)) : (s.isArabic)) ? 'الكلام اللي كتبته لسه ماتحفظش.' : 'The text you wrote is not saved yet.',
        child: page!,
      ),
      child: _page(s),
    );
  }

  Widget _page(VoiceNoteStrings s) {
    return RtlScaffold(
      isArabic: s.isArabic,
      appBar: AppBar(
        title: Text((mutOn(13543) ? (!(widget.initialText.trim().isEmpty)) : mutOn(13544) ? (widget.initialText.trim().isNotEmpty) : (widget.initialText.trim().isEmpty)) ? s.typeText : s.editText),
        leading: IconButton(
          key: const Key('voice_note_text_cancel'),
          tooltip: s.cancel,
          icon: const Icon(Icons.close),
          onPressed: (mutOn(13545) ? (!(_saving)) : (_saving)) ? null : () => Navigator.of(context).maybePop((mutOn(13546) ? (true) : (false))),
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: (mutOn(13547) ? (!(_saving)) : (_saving))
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
              if ((mutOn(13548) ? (!(_failed)) : (_failed)))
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
                  enabled: (mutOn(13549) ? (_saving) : (!_saving)),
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
