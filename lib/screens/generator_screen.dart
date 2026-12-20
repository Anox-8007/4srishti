import 'package:flutter/material.dart';

import '../gemini.dart';
import '../models.dart';
import '../storage.dart';
import '../subject_style.dart';
import '../widgets.dart';
import '../nav.dart';
import '../theme.dart';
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

  @override
  void initState() {
    super.initState();
    final wanted = makeSubject.value;
    if (wanted != null) {
      _subject = wanted;
      makeSubject.value = null;
    }
  }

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
    final chapters = store.chaptersFor(subject);
    final templates = store.templatesFor(subject);
    if (_templateId != null && !templates.any((t) => t.id == _templateId)) _templateId = null;
    final template = templates.isEmpty
        ? null
        : templates.firstWhere((t) => t.id == _templateId, orElse: () => templates.first);
    final canGenerate = template != null && _selected.isNotEmpty;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              const ColourHeader(
                title: 'Make a paper',
                subtitle: 'Pick what to practise. The app writes the questions and the answers.',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Step(
                      number: 1,
                      title: 'Subject',
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(children: [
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
                        ]),
                      ),
                    ),
                    _Step(
                      number: 2,
                      title: 'Chapters',
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          ActionChip(label: const Text('Latest chapter'), onPressed: () => _preset('latest')),
                          ActionChip(label: const Text('Weak areas only'), onPressed: () => _preset('weak')),
                          ActionChip(label: const Text('Exam mix'), onPressed: () => _preset('mix')),
                        ]),
                        const SizedBox(height: 8),
                        if (chapters.isEmpty)
                          Text('No $subject chapters yet. Add one in Subjects.',
                              style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
                        for (final c in chapters)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: _ChapterPick(
                              chapter: c,
                              selected: _selected.contains(c.id),
                              color: subjectStyle(subject),
                              onChanged: (v) => setState(() => v ? _selected.add(c.id) : _selected.remove(c.id)),
                            ),
                          ),
                      ]),
                    ),
                    _Step(
                      number: 3,
                      title: 'Format',
                      child: template == null
                          ? Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(color: AppColors.reviewBg, borderRadius: BorderRadius.circular(14)),
                              child: Text('Add a sample paper for $subject first, in Subjects. Papers always follow a sample paper\'s format.',
                                  style: const TextStyle(color: AppColors.reviewFg, fontWeight: FontWeight.w700)),
                            )
                          : DropdownButtonFormField<String>(
                              // ignore: deprecated_member_use
                              value: template.id,
                              isExpanded: true,
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.description_rounded, color: AppColors.blue),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(color: AppColors.blue, width: 2),
                                ),
                              ),
                              items: [
                                for (final t in templates)
                                  DropdownMenuItem(
                                    value: t.id,
                                    child: Text('${t.name} · ${t.totalMarks} marks',
                                        overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                                  ),
                              ],
                              onChanged: (v) => setState(() => _templateId = v),
                            ),
                    ),
                    _Step(
                      number: 4,
                      title: 'How hard?',
                      child: Row(children: [
                        for (final (label, bg, fg) in const [
                          ('Easy', AppColors.easyBg, AppColors.easyFg),
                          ('Medium', Color(0xFFFFF1D6), Color(0xFF7A4700)),
                          ('Hard', AppColors.reviewBg, AppColors.reviewFg),
                        ])
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(right: label == 'Hard' ? 0 : 8),
                              child: _Difficulty(
                                label: label,
                                bg: bg,
                                fg: fg,
                                selected: _difficulty == label,
                                onTap: () => setState(() => _difficulty = label),
                              ),
                            ),
                          ),
                      ]),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!canGenerate && template != null)
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text('Choose at least one chapter.',
                    textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700)),
              ),
            BigButton(
              label: 'Make my paper',
              icon: Icons.auto_awesome_rounded,
              onPressed: canGenerate ? _generate : null,
            ),
          ]),
        ),
      ],
    );
  }
}

/// A numbered white card, one per choice.
class _Step extends StatelessWidget {
  final int number;
  final String title;
  final Widget child;
  const _Step({required this.number, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: AppColors.blue, shape: BoxShape.circle),
              child: Text('$number', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
            ),
            const SizedBox(width: 8),
            Text(title, style: displayStyle(17)),
          ]),
          const SizedBox(height: 10),
          child,
        ]),
      ),
    );
  }
}

class _ChapterPick extends StatelessWidget {
  final Chapter chapter;
  final bool selected;
  final SubjectStyle color;
  final ValueChanged<bool> onChanged;
  const _ChapterPick({required this.chapter, required this.selected, required this.color, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: selected ? color.seed : AppColors.line, width: 2),
    );
    return Material(
      color: selected ? color.tint : AppColors.background,
      shape: shape,
      child: CheckboxListTile(
        shape: shape,
        dense: true,
        value: selected,
        activeColor: color.seed,
        controlAffinity: ListTileControlAffinity.leading,
        onChanged: (v) => onChanged(v == true),
        title: Text(chapter.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        subtitle: Text('${plural(chapter.pages, 'page')} · ${plural(chapter.concepts.length, 'idea')}',
            style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.muted)),
        secondary: StatusBadge(chapter.status),
      ),
    );
  }
}

class _Difficulty extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;
  final bool selected;
  final VoidCallback onTap;
  const _Difficulty({required this.label, required this.bg, required this.fg, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: selected ? fg : Colors.transparent, width: 2.5),
    );
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: bg,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(label, textAlign: TextAlign.center, style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 15)),
          ),
        ),
      ),
    );
  }
}
