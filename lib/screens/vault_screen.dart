import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../gemini.dart';
import '../models.dart';
import '../storage.dart';
import '../widgets.dart';
import 'template_editor.dart';

Future<List<PickedDoc>?> _pick(BuildContext context) async {
  final result = await FilePicker.platform.pickFiles(
    allowMultiple: true,
    type: FileType.custom,
    allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'heic', 'heif', 'pdf'],
    withData: true,
  );
  if (result == null || result.files.isEmpty) return null;
  final docs = <PickedDoc>[
    for (final f in result.files)
      if (f.bytes != null) PickedDoc(f.name, f.bytes!),
  ];
  if (docs.isEmpty && context.mounted) showMessage(context, 'Those files couldn\'t be read. Try again.');
  return docs.isEmpty ? null : docs;
}

/// Reads textbook pages with the AI, then lets the parent confirm the tags.
Future<void> uploadChapter(BuildContext context) async {
  final docs = await _pick(context);
  if (docs == null || !context.mounted) return;
  final ai = Gemini(store.apiKey, store.model);
  final draft = await runWithProgress(
    context,
    'Reading ${docs.length} file${docs.length == 1 ? '' : 's'}… This can take a minute.',
    () => ai.readChapter(docs, store.subjects, store.gradeTag),
  );
  if (draft == null || !context.mounted) return;
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => ConfirmChapterSheet(draft: draft),
  );
  if (saved == true && context.mounted) showMessage(context, 'Chapter saved');
}

/// Reads a sample paper's format, then opens it for checking.
Future<void> uploadSample(BuildContext context) async {
  final docs = await _pick(context);
  if (docs == null || !context.mounted) return;
  final ai = Gemini(store.apiKey, store.model);
  final template = await runWithProgress(
    context,
    'Reading the sample paper\'s format…',
    () => ai.readSamplePaper(docs, store.subjects),
  );
  if (template == null || !context.mounted) return;
  final saved = await Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => TemplateEditor(template: template, isNew: true)),
  );
  if (saved == true && context.mounted) showMessage(context, 'Format saved');
}

/// Tag, inspect or delete a chapter.
void chapterActions(BuildContext context, Chapter c) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text('${c.subject} · ${c.name}', style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${c.pages} pages · ${c.concepts.length} concepts\n${c.concepts.take(8).join(', ')}'),
          ),
          ListTile(
            leading: const Icon(Icons.check_circle_outline),
            title: const Text('Mark as easy'),
            onTap: () {
              store.setChapterStatus(c, Status.easy);
              Navigator.of(ctx).pop();
            },
          ),
          ListTile(
            leading: const Icon(Icons.flag_outlined),
            title: const Text('Mark as needs review'),
            onTap: () {
              store.setChapterStatus(c, Status.review);
              Navigator.of(ctx).pop();
            },
          ),
          if (c.status != Status.none)
            ListTile(
              leading: const Icon(Icons.clear),
              title: const Text('Clear tag'),
              onTap: () {
                store.setChapterStatus(c, Status.none);
                Navigator.of(ctx).pop();
              },
            ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text('Delete chapter'),
            onTap: () async {
              Navigator.of(ctx).pop();
              if (await confirm(context, 'Delete chapter?', '"${c.name}" will be removed from the vault.')) {
                await store.deleteChapter(c);
              }
            },
          ),
        ],
      ),
    ),
  );
}

/// Shows what the AI read from the pages, for the parent to confirm or change.
class ConfirmChapterSheet extends StatefulWidget {
  final ChapterDraft draft;
  const ConfirmChapterSheet({super.key, required this.draft});

  @override
  State<ConfirmChapterSheet> createState() => _ConfirmChapterSheetState();
}

class _ConfirmChapterSheetState extends State<ConfirmChapterSheet> {
  late String _subject;
  late final TextEditingController _chapter;
  late final TextEditingController _topic;

  @override
  void initState() {
    super.initState();
    _subject = store.subjects.contains(widget.draft.subject) ? widget.draft.subject : store.subjects.first;
    _chapter = TextEditingController(text: widget.draft.name);
    _topic = TextEditingController(text: widget.draft.topic);
  }

  @override
  void dispose() {
    _chapter.dispose();
    _topic.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_chapter.text.trim().isEmpty) {
      showMessage(context, 'Enter a chapter name');
      return;
    }
    final d = widget.draft;
    await store.saveChapter(Chapter(
      id: newId(),
      subject: _subject,
      name: _chapter.text.trim(),
      topic: _topic.text.trim(),
      language: d.language,
      text: d.text,
      pages: d.pages,
      concepts: d.concepts,
    ));
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final existing = store.chaptersFor(_subject).map((c) => c.name).toList();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              Icon(Icons.auto_awesome, color: scheme.primary, size: 20),
              const SizedBox(width: 8),
              Text('Suggested tags', style: Theme.of(context).textTheme.titleMedium),
            ]),
            const SizedBox(height: 4),
            Text('${widget.draft.pages} pages read · ${widget.draft.language}',
                style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              // ignore: deprecated_member_use
              value: _subject,
              decoration: const InputDecoration(labelText: 'Subject', border: OutlineInputBorder()),
              items: [for (final s in store.subjects) DropdownMenuItem(value: s, child: Text(s))],
              onChanged: (v) => setState(() => _subject = v ?? _subject),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _chapter,
              decoration: const InputDecoration(labelText: 'Chapter', border: OutlineInputBorder()),
            ),
            if (existing.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Add these pages to an existing chapter:', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
              Wrap(
                spacing: 6,
                children: [
                  for (final name in existing.take(10))
                    ActionChip(label: Text(name), onPressed: () => setState(() => _chapter.text = name)),
                ],
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _topic,
              decoration: const InputDecoration(labelText: 'Topic', border: OutlineInputBorder()),
            ),
            if (widget.draft.concepts.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Concepts found: ${widget.draft.concepts.take(12).join(', ')}',
                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
            ],
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: const Text('Confirm')),
          ],
        ),
      ),
    );
  }
}
