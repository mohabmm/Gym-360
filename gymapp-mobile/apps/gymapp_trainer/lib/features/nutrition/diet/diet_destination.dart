import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../templates/diet_templates_api.dart';
import 'diet_api.dart';
import 'diet_draft.dart';
import 'diet_editor_strings.dart';

/// Where the editor saves what the coach writes, and what it says about it.
sealed class DietDestination {
  const DietDestination();

  /// The page's title; [client] is their first name once it is loaded.
  String title(DietEditorStrings s, DietDraft draft, String? client);

  String saveLabel(DietEditorStrings s, DietDraft draft, String? client);

  /// Said once it is saved.
  String savedText(DietEditorStrings s, DietDraft draft);

  /// Under the plan's name while the coach types it.
  String? nameHelp(DietEditorStrings s) => null;

  Future<void> save(WidgetRef ref, DietDraft draft);
}

/// A client's own diet: saving sends it to their app.
class ClientDestination extends DietDestination {
  final String clientId;

  const ClientDestination(this.clientId);

  @override
  String title(DietEditorStrings s, DietDraft draft, String? client) =>
      client != null ? s.planOf(client) : ((mutOn(8895) ? (!(draft.isEdit)) : (draft.isEdit)) ? s.editDiet : s.writeTitle);

  @override
  String saveLabel(DietEditorStrings s, DietDraft draft, String? client) => (mutOn(8896) ? (!(draft.isEdit)) : (draft.isEdit)) ? s.saveEdit : s.sendTo(client);

  @override
  String savedText(DietEditorStrings s, DietDraft draft) => (mutOn(8897) ? (!(draft.isEdit)) : (draft.isEdit)) ? s.edited : s.sent;

  @override
  Future<void> save(WidgetRef ref, DietDraft draft) => ref.read(dietApiProvider).write(clientId: clientId, draft: draft);
}

/// A template of the coach's own: no client hears of it. [templateId] null = a new one.
class TemplateDestination extends DietDestination {
  final String? templateId;

  const TemplateDestination({this.templateId});

  @override
  String title(DietEditorStrings s, DietDraft draft, String? client) => templateId == null ? s.newTemplate : s.editTemplate;

  @override
  String saveLabel(DietEditorStrings s, DietDraft draft, String? client) => templateId == null ? s.saveTemplate : s.saveEdit;

  @override
  String savedText(DietEditorStrings s, DietDraft draft) => s.templateSaved;

  @override
  String? nameHelp(DietEditorStrings s) => s.templateNameHelp;

  @override
  Future<void> save(WidgetRef ref, DietDraft draft) => ref.read(dietTemplatesApiProvider).save(draft, id: templateId);
}
