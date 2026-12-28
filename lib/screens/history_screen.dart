import 'package:flutter/material.dart';

import '../models.dart';
import '../pdf/output.dart';
import '../pdf/paper_html.dart';
import '../pdf/prepared_pdf.dart';
import '../profile.dart';
import '../storage.dart';
import '../subject_style.dart';
import '../theme.dart';
import '../widgets.dart';

PaperHeading _heading(Paper p) => PaperHeading.of(store.profile, p, store.gradeTag);

/// Opens the question paper or answer key as a printable PDF.
Future<void> openPaper(Paper p, {required bool answerKey}) {
  final name = '${p.subject} ${p.code} ${answerKey ? 'answer key' : 'question paper'}';
  final html = answerKey
      ? answerKeyHtml(p, autoPrint: isWebOutput)
      : questionPaperHtml(p, heading: _heading(p), autoPrint: isWebOutput);
  return openPrintable(html, name);
}

/// Makes the PDF file, then opens the share sheet (Print, Save to Files,
/// WhatsApp). On the web the share needs a fresh tap, so a "PDF ready" box
/// with a Share button comes up first.
Future<void> sharePaper(BuildContext context, Paper p, {required bool answerKey}) async {
  final fileName = pdfFileName(p.subject, p.code, answerKey);
  final html = answerKey
      ? answerKeyHtml(p, forPdf: isWebOutput)
      : questionPaperHtml(p, heading: _heading(p), forPdf: isWebOutput);
  final pdf = await runWithProgress(context, 'Making the PDF…', () => preparePdf(html, fileName));
  if (pdf == null || !context.mounted) return;
  if (!isWebOutput) {
    await sharePreparedPdf(pdf);
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('PDF ready'),
      content: Text(fileName),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
        FilledButton.icon(
          onPressed: () {
            sharePreparedPdf(pdf);
            Navigator.of(ctx).pop();
          },
          icon: const Icon(Icons.ios_share, size: 18),
          label: const Text('Share'),
        ),
      ],
    ),
  );
}

Future<void> _chooseShare(BuildContext context, Paper p) async {
  final answerKey = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          leading: const Icon(Icons.description_outlined),
          title: const Text('Question paper PDF'),
          onTap: () => Navigator.of(ctx).pop(false),
        ),
        ListTile(
          leading: const Icon(Icons.key_outlined),
          title: const Text('Answer key PDF'),
          onTap: () => Navigator.of(ctx).pop(true),
        ),
      ]),
    ),
  );
  if (answerKey != null && context.mounted) await sharePaper(context, p, answerKey: answerKey);
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String? _filter; // a subject, or null for all

  Future<void> _open(Paper p, {required bool answerKey}) async {
    try {
      await openPaper(p, answerKey: answerKey);
    } catch (e) {
      if (mounted) showMessage(context, 'Couldn\'t open the PDF: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = store.sortedPapers;
    final subjects = {for (final p in all) p.subject}.toList();
    if (_filter != null && !subjects.contains(_filter)) _filter = null;
    final papers = _filter == null ? all : all.where((p) => p.subject == _filter).toList();
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final thisWeek = all.where((p) => p.createdAt.isAfter(weekAgo)).length;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        ColourHeader(
          title: 'My papers',
          subtitle: '${plural(all.length, 'paper')} made${thisWeek > 0 ? ' · $thisWeek this week' : ''}',
          bottom: subjects.length < 2
              ? null
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    _FilterPill(label: 'All', selected: _filter == null, onTap: () => setState(() => _filter = null)),
                    for (final s in subjects)
                      _FilterPill(label: s, selected: _filter == s, onTap: () => setState(() => _filter = s)),
                  ]),
                ),
        ),
        if (papers.isEmpty)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Text('Papers you make appear here, ready to reopen, print or share.',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(children: [
            for (final p in papers)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SoftCard(
                  padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      SubjectAvatar(p.subject),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${p.subject} · ${p.chapterNames.join(', ')}',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                          Text('${p.code} · ${p.difficulty} · ${p.totalMarks} marks · ${formatDate(p.createdAt)}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted)),
                        ]),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'More',
                        onSelected: (v) async {
                          if (v == 'share') await _chooseShare(context, p);
                          if (v == 'delete' &&
                              context.mounted &&
                              await confirm(context, 'Delete paper?', 'Paper ${p.code} will be removed from My papers.')) {
                            await store.deletePaper(p);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'share', child: Text('Share PDF')),
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      ),
                    ]),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Row(children: [
                        Expanded(
                          child: _PaperButton(
                            label: 'Questions',
                            icon: Icons.description_rounded,
                            bg: AppColors.blueSoft,
                            fg: AppColors.blue,
                            onTap: () => _open(p, answerKey: false),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _PaperButton(
                            label: 'Answer key',
                            icon: Icons.key_rounded,
                            bg: AppColors.yellowSoft,
                            fg: const Color(0xFF7A4700),
                            onTap: () => _open(p, answerKey: true),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 8),
                    Row(children: [
                      const Text('How did it go?', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted)),
                      const SizedBox(width: 6),
                      _TagPill(
                        label: 'Easy',
                        selected: p.status == Status.easy,
                        bg: AppColors.easyBg,
                        fg: AppColors.easyFg,
                        onTap: () => store.setPaperStatus(p, p.status == Status.easy ? Status.none : Status.easy),
                      ),
                      const SizedBox(width: 6),
                      _TagPill(
                        label: 'Needs review',
                        selected: p.status == Status.review,
                        bg: AppColors.reviewBg,
                        fg: AppColors.reviewFg,
                        onTap: () => store.setPaperStatus(p, p.status == Status.review ? Status.none : Status.review),
                      ),
                    ]),
                  ]),
                ),
              ),
          ]),
        ),
      ],
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterPill({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Semantics(
          selected: selected,
          button: true,
          child: Material(
            color: selected ? Colors.white : Colors.white.withValues(alpha: 0.18),
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text(label,
                    style: TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 13, color: selected ? AppColors.blue : Colors.white)),
              ),
            ),
          ),
        ),
      );
}

class _PaperButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;
  const _PaperButton({required this.label, required this.icon, required this.bg, required this.fg, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: fg)),
            ]),
          ),
        ),
      );
}

class _TagPill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;
  const _TagPill({required this.label, required this.selected, required this.bg, required this.fg, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? bg : Colors.white,
          shape: StadiumBorder(side: BorderSide(color: selected ? fg : AppColors.line, width: 1.5)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              child: Text(label,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: selected ? fg : AppColors.muted)),
            ),
          ),
        ),
      );
}
