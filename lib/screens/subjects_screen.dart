import 'package:flutter/material.dart';

import '../models.dart';
import '../nav.dart';
import '../storage.dart';
import '../subject_style.dart';
import '../theme.dart';
import '../widgets.dart';
import 'template_editor.dart';
import 'vault_screen.dart';

void openSubject(BuildContext context, String subject) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => SubjectScreen(subject: subject)));
}

/// The Subjects tab: add pages or sample papers, then pick a subject.
class SubjectsScreen extends StatelessWidget {
  const SubjectsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        ColourHeader(title: 'Subjects', subtitle: store.gradeTag),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                  child: _AddCard(
                    icon: Icons.photo_camera_back_rounded,
                    title: 'Add a chapter',
                    subtitle: 'Textbook photos or PDF',
                    color: const Color(0xFFE2F5E8),
                    fg: const Color(0xFF1F5E39),
                    onTap: () => uploadChapter(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _AddCard(
                    icon: Icons.description_rounded,
                    title: 'Add a sample paper',
                    subtitle: 'Saved as a format',
                    color: AppColors.yellowSoft,
                    fg: const Color(0xFF7A4700),
                    onTap: () => uploadSample(context),
                  ),
                ),
              ]),
              const SizedBox(height: 18),
              Text('My subjects', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              SubjectGrid(onTap: (s) => openSubject(context, s)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Three-across grid of every subject, with its chapter count.
class SubjectGrid extends StatelessWidget {
  final void Function(String subject) onTap;
  const SubjectGrid({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final subjects = store.subjects;
    return LayoutBuilder(builder: (context, box) {
      final columns = box.maxWidth > 560 ? 5 : 3;
      return GridView.count(
        crossAxisCount: columns,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 128 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6),
        children: [
          for (final s in subjects)
            Builder(builder: (context) {
              final chapters = store.chaptersFor(s);
              return SubjectTile(
                subject: s,
                caption: plural(chapters.length, 'chapter'),
                needsReview: chapters.any((c) => c.status == Status.review),
                onTap: () => onTap(s),
              );
            }),
        ],
      );
    });
  }
}

class _AddCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Color fg;
  final VoidCallback onTap;
  const _AddCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.fg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: fg, size: 30),
            const SizedBox(height: 8),
            Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: fg)),
            Text(subtitle,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg.withValues(alpha: 0.85))),
          ]),
        ),
      ),
    );
  }
}

/// One subject: its chapters and sample-paper formats.
class SubjectScreen extends StatefulWidget {
  final String subject;
  const SubjectScreen({super.key, required this.subject});

  @override
  State<SubjectScreen> createState() => _SubjectScreenState();
}

class _SubjectScreenState extends State<SubjectScreen> {
  bool _formats = false;

  @override
  Widget build(BuildContext context) {
    final subject = widget.subject;
    final style = subjectStyle(subject);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        // Oldest first, so the numbers follow the textbook's order.
        final chapters = List.of(store.chaptersFor(subject))..sort((a, b) => a.createdAt.compareTo(b.createdAt));
        final templates = store.templatesFor(subject);
        final review = chapters.where((c) => c.status == Status.review).length;
        return Scaffold(
          body: ListView(
            padding: EdgeInsets.zero,
            children: [
              ColourHeader(
                title: subject,
                subtitle: [
                  plural(chapters.length, 'chapter'),
                  if (review > 0) '$review need${review == 1 ? 's' : ''} review'
                ].join(' · '),
                color: style.seed,
                leading: HeaderIconButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).pop(),
                ),
                bottom: _Toggle(
                  left: 'Chapters',
                  right: 'Paper formats (${templates.length})',
                  rightSelected: _formats,
                  color: style.seed,
                  onChanged: (v) => setState(() => _formats = v),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _formats ? _formatList(context, templates, style) : _chapterList(context, chapters, style),
                ),
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
              child: BigButton(
                label: 'Make a $subject paper',
                icon: Icons.auto_awesome_rounded,
                onPressed: () {
                  openMakeFor(subject);
                  Navigator.of(context).popUntil((r) => r.isFirst);
                },
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _chapterList(BuildContext context, List<Chapter> chapters, SubjectStyle style) => [
        _DashedButton(
          label: 'Add a chapter (photos or PDF)',
          icon: Icons.upload_rounded,
          color: style.seed,
          tint: style.tint,
          onTap: () => uploadChapter(context),
        ),
        const SizedBox(height: 10),
        if (chapters.isEmpty) const _Empty('No chapters yet. Add photos or a PDF of the first one.'),
        for (final (i, c) in chapters.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SoftCard(
              padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
              onTap: () => chapterActions(context, c),
              child: Row(children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: style.tint, borderRadius: BorderRadius.circular(12)),
                  child: Text((i + 1).toString().padLeft(2, '0'), style: displayStyle(18, color: style.seed)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    Text(
                      [if (c.topic.isNotEmpty) c.topic, plural(c.pages, 'page'), plural(c.concepts.length, 'idea')]
                          .join(' · '),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted),
                    ),
                  ]),
                ),
                StatusBadge(c.status),
                const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
              ]),
            ),
          ),
      ];

  List<Widget> _formatList(BuildContext context, List<StyleTemplate> templates, SubjectStyle style) => [
        _DashedButton(
          label: 'Add a sample paper',
          icon: Icons.upload_rounded,
          color: style.seed,
          tint: style.tint,
          onTap: () => uploadSample(context),
        ),
        const SizedBox(height: 10),
        if (templates.isEmpty) const _Empty('Add a sample question paper. New papers copy its format exactly.'),
        for (final t in templates)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SoftCard(
              padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => TemplateEditor(template: t, isNew: false)),
              ),
              child: Row(children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(color: style.tint, borderRadius: BorderRadius.circular(12)),
                  child: Icon(Icons.description_rounded, color: style.seed),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    Text(
                      [
                        plural(t.sections.length, 'section'),
                        '${t.totalMarks} marks',
                        if (t.timeAllowed.isNotEmpty) t.timeAllowed
                      ].join(' · '),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted),
                    ),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
              ]),
            ),
          ),
      ];
}

class _Toggle extends StatelessWidget {
  final String left;
  final String right;
  final bool rightSelected;
  final Color color;
  final ValueChanged<bool> onChanged;
  const _Toggle(
      {required this.left,
      required this.right,
      required this.rightSelected,
      required this.color,
      required this.onChanged});

  Widget _half(String label, bool selected, VoidCallback onTap) => Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: Material(
            color: selected ? Colors.white : Colors.transparent,
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: selected ? color : Colors.white,
                    )),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(999)),
      child: Row(children: [
        _half(left, !rightSelected, () => onChanged(false)),
        const SizedBox(width: 4),
        _half(right, rightSelected, () => onChanged(true)),
      ]),
    );
  }
}

class _DashedButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final Color tint;
  final VoidCallback onTap;
  const _DashedButton(
      {required this.label, required this.icon, required this.color, required this.tint, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: color.withValues(alpha: 0.45), width: 2),
    );
    return Material(
      color: tint,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: color),
            const SizedBox(width: 8),
            Flexible(child: Text(label, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: color))),
          ]),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final String text;
  const _Empty(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Text(text,
            textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
      );
}
