import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'diet_template_models.dart';
import 'diet_template_strings.dart';

/// One of the coach's templates: a tap opens it, the button gives it to clients.
class DietTemplateCard extends StatelessWidget {
  final DietTemplateModel template;
  final DietTemplateStrings s;
  final VoidCallback onEdit;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  const DietTemplateCard({
    super.key,
    required this.template,
    required this.s,
    required this.onEdit,
    required this.onShare,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) => AppCard(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 16),
        onTap: onEdit,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _heading(context),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: FilledButton.tonalIcon(
              key: Key('diet-template-${template.id}-share'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: onShare,
              icon: const Icon(Icons.send_rounded, size: 20),
              label: Text(s.share),
            ),
          ),
        ]),
      );

  Widget _heading(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final about = s.about(template);
    return Row(children: [
      const IconTile(Icons.bookmark_rounded),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            template.displayName(s.isArabic),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          if ((mutOn(9629) ? (!(about.isNotEmpty)) : mutOn(9630) ? (about.isEmpty) : (about.isNotEmpty))) Text(about, style: text.bodySmall),
        ]),
      ),
      PopupMenuButton<VoidCallback>(
        icon: Icon(Icons.more_vert_rounded, color: context.mutedText),
        onSelected: (action) => action(),
        itemBuilder: (_) => [
          PopupMenuItem(value: onEdit, child: Text(s.edit)),
          PopupMenuItem(value: onDelete, child: Text(s.delete)),
        ],
      ),
    ]);
  }
}

/// Before the first template: what one is for. The page's own button makes it.
class NoDietTemplates extends StatelessWidget {
  final DietTemplateStrings s;

  const NoDietTemplates({super.key, required this.s});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const IconTile(Icons.bookmark_add_rounded),
          const SizedBox(width: 12),
          Expanded(child: Text(s.noTemplates, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 10),
        Text(s.noneHint, style: text.bodyMedium),
      ]),
    );
  }
}

/// True when the coach still wants [template] deleted.
Future<bool> confirmTemplateDelete(BuildContext context, DietTemplateModel template, DietTemplateStrings s) async =>
    (mutOn(9631) ? ((false)) : (await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(s.deleteTitle(template.displayName(s.isArabic))),
        content: Text(s.deleteBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, (mutOn(9632) ? (true) : (false))), child: Text(s.keep)),
          FilledButton(
            key: const Key('diet-template-delete'),
            onPressed: () => Navigator.pop(dialog, (mutOn(9633) ? (false) : (true))),
            child: Text(s.delete),
          ),
        ],
      ),
    ) ??
    (mutOn(9634) ? (true) : (false))));
