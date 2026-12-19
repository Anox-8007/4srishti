import 'package:flutter/material.dart';

import '../gemini.dart';
import '../models.dart';
import '../storage.dart';
import '../subject_style.dart';
import '../widgets.dart';
import 'history_screen.dart';

class GeneratorScreen extends StatefulWidget {
  final VoidCallback onGenerated;
  const GeneratorScreen({super.key, required this.onGenerated});

  @override
  State<GeneratorScreen> createState() => _GeneratorScreenState();
}

class _GeneratorScreenState extends State<GeneratorScreen> {
  static String? _subject; // kept while switching tabs
  final Set<String> _selected = {};
  String? _templateId;
  String _difficulty = 'Medium';

  String get subject {
    final s = _subject;
    if (s != null && store.subjects.contains(s)) return s;
    return store.subjects.first;
  }

  void _pickSubject(String s) {
    setState(() {
      _subject = s;
      _selected.clear();
      _templateId = null;
    });
  }

  void _preset(String name) {
    final chapters = store.chaptersFor(subject);
    if (chapters.isEmpty) {
      showMessage(context, 'No chapters for $subject yet. Upload one in the vault.');
      return;
    }
    setState(() {
      _selected.clear();
      switch (name) {
        case 'latest':
          _selected.add(chapters.first.id);
        case 'weak':
          _selected.addAll(chapters.where((c) => c.status == Status.review).map((c) => c.id));
        case 'mix':
          _selected.addAll(chapters.map((c) => c.id));
      }
    });
    if (name == 'weak' && _selected.isEmpty) {
      showMessage(context, 'No $subject chapters are tagged "Needs review" yet.');
    }
  }

  Future<void> _generate() async {
    final templates = store.templatesFor(subject);
    final template = templates.firstWhere((t) => t.id == _templateId, orElse: () => templates.first);
    final chapters = store.chaptersFor(subject).where((c) => _selected.contains(c.id)).toList();
    if (chapters.isEmpty) {
      showMessage(context, 'Choose at least one chapter');
      return;
    }
    final ai = Gemini(store.apiKey, store.model);
    final sections = await runWithProgress(
      context,
      'Writing the question paper and answer key… This can take a minute or two.',
      () => ai.generatePaper(template: template, chapters: chapters, difficulty: _difficulty),
    );
    if (sections == null || !mounted) return;

    final paper = Paper(
      id: newId(),
      code: store.nextPaperCode(subject),
      subject: subject,
      gradeTag: store.gradeTag,
      chapterIds: chapters.map((c) => c.id).toList(),
      chapterNames: chapters.map((c) => c.name).toList(),
      templateName: template.name,
      difficulty: _difficulty,
      title: template.title,
      subtitle: template.subtitle,
      headerFields: template.headerFields,
      timeAllowed: template.timeAllowed,
      totalMarks: template.totalMarks,
      instructions: template.instructions,
      numbering: template.numbering,
      sections: sections,
    );
    await store.addPaper(paper);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Papers ready'),
        content: Text('${paper.subject} · ${paper.chapterNames.join(', ')}\nPaper ID ${paper.code} · ${paper.totalMarks} marks'),
        actions: [
          TextButton(onPressed: () => openPaper(paper, answerKey: true), child: const Text('Answer key')),
          FilledButton(onPressed: () => openPaper(paper, answerKey: false), child: const Text('Question paper')),
        ],
      ),
    );
    if (mounted) {
      setState(_selected.clear);
      widget.onGenerated();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final chapters = store.chaptersFor(subject);
    final templates = store.templatesFor(subject);
    if (_templateId != null && !templates.any((t) => t.id == _templateId)) _templateId = null;
    final template = templates.isEmpty
        ? null
        : templates.firstWhere((t) => t.id == _templateId, orElse: () => templates.first);
    final canGenerate = template != null && _selected.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final s in store.subjects)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Builder(builder: (context) {
                    final saved = store.chaptersFor(s);
                    return SubjectChip(
                      subject: s,
                      selected: s == subject,
                      count: saved.length,
                      needsReview: saved.any((c) => c.status == Status.review),
                      onTap: () => _pickSubject(s),
                    );
                  }),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              Text('Quick pick', style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(spacing: 8, children: [
                ActionChip(label: const Text('Latest chapter'), onPressed: () => _preset('latest')),
                ActionChip(label: const Text('Weak areas only'), onPressed: () => _preset('weak')),
                ActionChip(label: const Text('Exam mix'), onPressed: () => _preset('mix')),
              ]),
              const SizedBox(height: 16),
              Text('Chapters', style: theme.textTheme.labelLarge),
              if (chapters.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text('No $subject chapters yet. Upload one in the vault.', style: TextStyle(color: scheme.onSurfaceVariant)),
                ),
              for (final c in chapters)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _selected.contains(c.id),
                  onChanged: (v) => setState(() => v == true ? _selected.add(c.id) : _selected.remove(c.id)),
                  title: Text(c.name),
                  subtitle: Text('${c.pages} pages · ${c.concepts.length} concepts'),
                  secondary: StatusBadge(c.status),
                ),
              const SizedBox(height: 16),
              Text('Format', style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              if (template == null)
                Card(
                  color: scheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text('Upload a sample paper for $subject first. Papers always follow a sample paper\'s format.',
                        style: TextStyle(color: scheme.onErrorContainer)),
                  ),
                )
              else
                DropdownButtonFormField<String>(
                  // ignore: deprecated_member_use
                  value: template.id,
                  decoration: const InputDecoration(border: OutlineInputBorder()),
                  items: [
                    for (final t in templates)
                      DropdownMenuItem(value: t.id, child: Text('${t.name} · ${t.totalMarks} marks')),
                  ],
                  onChanged: (v) => setState(() => _templateId = v),
                ),
              const SizedBox(height: 16),
              Text('Difficulty', style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'Easy', label: Text('Easy')),
                  ButtonSegment(value: 'Medium', label: Text('Medium')),
                  ButtonSegment(value: 'Hard', label: Text('Hard')),
                ],
                selected: {_difficulty},
                onSelectionChanged: (v) => setState(() => _difficulty = v.first),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: canGenerate ? _generate : null,
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Generate papers'),
              ),
              if (!canGenerate && template != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Choose at least one chapter.', textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
