import 'package:flutter/material.dart';

import '../models.dart';
import '../storage.dart';
import '../widgets.dart';

const sectionTypes = <String, String>{
  'mcq': 'Multiple choice',
  'fill_blanks': 'Fill in the blanks',
  'true_false': 'True or false',
  'match': 'Match the following',
  'one_word': 'One word',
  'short': 'Short answer',
  'long': 'Long answer',
  'picture': 'Picture based',
  'passage': 'Read the passage and answer',
  'other': 'Other',
};

/// Lets the parent check the format the AI read from a sample paper.
class TemplateEditor extends StatefulWidget {
  final StyleTemplate template;
  final bool isNew;
  const TemplateEditor({super.key, required this.template, required this.isNew});

  @override
  State<TemplateEditor> createState() => _TemplateEditorState();
}

class _TemplateEditorState extends State<TemplateEditor> {
  late final StyleTemplate t;
  late final TextEditingController _name;
  late final TextEditingController _title;
  late final TextEditingController _time;
  late final TextEditingController _total;

  @override
  void initState() {
    super.initState();
    // Edit a copy, so cancelling leaves the saved format untouched.
    t = StyleTemplate.fromJson(widget.template.toJson());
    _name = TextEditingController(text: t.name);
    _title = TextEditingController(text: t.title);
    _time = TextEditingController(text: t.timeAllowed);
    _total = TextEditingController(text: '${t.totalMarks}');
  }

  @override
  void dispose() {
    _name.dispose();
    _title.dispose();
    _time.dispose();
    _total.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    t.name = _name.text.trim().isEmpty ? 'Sample paper format' : _name.text.trim();
    t.title = _title.text.trim();
    t.timeAllowed = _time.text.trim();
    t.totalMarks = toInt(_total.text, t.computedTotal);
    if (t.sections.isEmpty) {
      showMessage(context, 'A format needs at least one section');
      return;
    }
    if (t.totalMarks != t.computedTotal) {
      final ok = await confirm(
        context,
        'Marks don\'t add up',
        'The sections add up to ${t.computedTotal} marks, but the total is ${t.totalMarks}. Save the total as ${t.computedTotal}?',
        action: 'Use ${t.computedTotal}',
      );
      if (!ok) return;
      t.totalMarks = t.computedTotal;
    }
    await store.saveTemplate(t);
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    if (await confirm(context, 'Delete format?', '"${t.name}" will be removed. Papers already made stay in History.')) {
      await store.deleteTemplate(widget.template);
      if (mounted) Navigator.of(context).pop(false);
    }
  }

  Future<void> _editSection(int i) async {
    final s = t.sections[i];
    final heading = TextEditingController(text: s.heading);
    final count = TextEditingController(text: '${s.count}');
    final marks = TextEditingController(text: '${s.marksEach}');
    final any = TextEditingController(text: s.answerAny == null ? '' : '${s.answerAny}');
    final numbering = TextEditingController(text: s.numbering);
    final part = TextEditingController(text: s.part);
    var type = sectionTypes.containsKey(s.type) ? s.type : 'other';
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text('Section ${i + 1}'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: heading, decoration: const InputDecoration(labelText: 'Heading')),
              DropdownButtonFormField<String>(
                // ignore: deprecated_member_use
                value: type,
                decoration: const InputDecoration(labelText: 'Question type'),
                items: [for (final e in sectionTypes.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                onChanged: (v) => setD(() => type = v ?? type),
              ),
              TextField(controller: count, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Number of questions')),
              TextField(controller: marks, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Marks for each question')),
              TextField(controller: any, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Answer any (leave empty if all)')),
              TextField(
                controller: numbering,
                decoration: const InputDecoration(
                  labelText: 'Question numbers',
                  helperText: 'How the first question is numbered, e.g. i) or 1. or क). Empty: number across the paper.',
                  helperMaxLines: 2,
                ),
              ),
              TextField(
                controller: part,
                decoration: const InputDecoration(
                  labelText: 'New part heading (optional)',
                  helperText: 'A big heading printed above this section, e.g. अपठित गद्यांश',
                  helperMaxLines: 2,
                ),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Done')),
          ],
        ),
      ),
    );
    if (saved == true) {
      setState(() {
        s.heading = heading.text.trim();
        s.type = type;
        s.count = toInt(count.text, s.count).clamp(1, 100);
        s.marksEach = toInt(marks.text, s.marksEach).clamp(0, 100);
        final a = toInt(any.text, 0);
        s.answerAny = a > 0 && a < s.count ? a : null;
        s.numbering = numbering.text.trim();
        s.part = part.text.trim();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mismatch = toInt(_total.text, t.computedTotal) != t.computedTotal;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isNew ? 'Check the format' : 'Paper format'),
        actions: [
          if (!widget.isNew) IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: _delete),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.isNew)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('This is the format read from the sample paper. Check the sections, question counts and marks, then save. New papers will copy it exactly.',
                  style: TextStyle(color: scheme.onSurfaceVariant)),
            ),
          DropdownButtonFormField<String>(
            // ignore: deprecated_member_use
            value: store.subjects.contains(t.subject) ? t.subject : store.subjects.first,
            decoration: const InputDecoration(labelText: 'Subject', border: OutlineInputBorder()),
            items: [for (final s in store.subjects) DropdownMenuItem(value: s, child: Text(s))],
            onChanged: (v) => setState(() => t.subject = v ?? t.subject),
          ),
          const SizedBox(height: 12),
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Format name', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: _title, decoration: const InputDecoration(labelText: 'Heading on the paper', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: TextField(controller: _time, decoration: const InputDecoration(labelText: 'Time allowed', border: OutlineInputBorder()))),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _total,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Maximum marks',
                  border: const OutlineInputBorder(),
                  errorText: mismatch ? 'Sections add up to ${t.computedTotal}' : null,
                ),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          Text('Sections', style: Theme.of(context).textTheme.titleMedium),
          for (var i = 0; i < t.sections.length; i++)
            Card(
              child: ListTile(
                title: Text(
                  '${t.sections[i].part.isEmpty ? '' : '${t.sections[i].part} · '}'
                  '${t.sections[i].heading.isEmpty ? 'Section ${i + 1}' : t.sections[i].heading}',
                ),
                subtitle: Text(
                  '${sectionTypes[t.sections[i].type] ?? t.sections[i].type} · ${t.sections[i].count} × ${t.sections[i].marksEach} marks'
                  '${t.sections[i].answerAny != null ? ' · answer any ${t.sections[i].answerAny}' : ''}'
                  ' = ${t.sections[i].sectionMarks}'
                  '${t.sections[i].numbering.isEmpty ? '' : ' · numbered ${t.sections[i].numbering}'}',
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _editSection(i),
              ),
            ),
          if (t.instructions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Instructions', style: Theme.of(context).textTheme.titleMedium),
            for (final ins in t.instructions) Padding(padding: const EdgeInsets.only(top: 4), child: Text('• $ins')),
          ],
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('Save format')),
        ],
      ),
    );
  }
}
