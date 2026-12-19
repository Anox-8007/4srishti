import 'package:flutter/material.dart';

import '../models.dart';
import '../pdf/output.dart';
import '../pdf/paper_html.dart';
import '../pdf/prepared_pdf.dart';
import '../storage.dart';
import '../subject_style.dart';
import '../widgets.dart';

/// Opens the question paper or answer key as a printable PDF.
Future<void> openPaper(Paper p, {required bool answerKey}) {
  final name = '${p.subject} ${p.code} ${answerKey ? 'answer key' : 'question paper'}';
  final html = answerKey
      ? answerKeyHtml(p, autoPrint: isWebOutput)
      : questionPaperHtml(p, autoPrint: isWebOutput);
  return openPrintable(html, name);
}

/// Makes the PDF file, then opens the share sheet (Print, Save to Files,
/// WhatsApp). On the web the share needs a fresh tap, so a "PDF ready" box
/// with a Share button comes up first.
Future<void> sharePaper(BuildContext context, Paper p, {required bool answerKey}) async {
  final fileName = pdfFileName(p.subject, p.code, answerKey);
  final html = answerKey ? answerKeyHtml(p, forPdf: isWebOutput) : questionPaperHtml(p, forPdf: isWebOutput);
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

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  Future<void> _open(BuildContext context, Paper p, {required bool answerKey}) async {
    try {
      await openPaper(p, answerKey: answerKey);
    } catch (e) {
      if (context.mounted) showMessage(context, 'Couldn\'t open the PDF: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final papers = store.sortedPapers;
    final scheme = Theme.of(context).colorScheme;
    if (papers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text('Papers you generate appear here, ready to reopen or reprint.',
              textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: papers.length,
      itemBuilder: (context, i) {
        final p = papers[i];
        return Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SubjectAvatar(p.subject, radius: 14),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('${p.subject} · ${p.chapterNames.join(', ')}',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (v) async {
                        if (v == 'delete' &&
                            await confirm(context, 'Delete paper?', 'Paper ${p.code} will be removed from History.')) {
                          await store.deletePaper(p);
                        }
                      },
                      itemBuilder: (_) => const [PopupMenuItem(value: 'delete', child: Text('Delete'))],
                    ),
                  ],
                ),
                Text('${formatDate(p.createdAt)} · ${p.totalMarks} marks · ${p.difficulty} · ${p.code}',
                    style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  OutlinedButton.icon(
                    onPressed: () => _open(context, p, answerKey: false),
                    icon: const Icon(Icons.description_outlined, size: 18),
                    label: const Text('Question paper'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _open(context, p, answerKey: true),
                    icon: const Icon(Icons.key_outlined, size: 18),
                    label: const Text('Answer key'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _chooseShare(context, p),
                    icon: const Icon(Icons.ios_share, size: 18),
                    label: const Text('Share PDF'),
                  ),
                ]),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  ChoiceChip(
                    label: const Text('Easy'),
                    selected: p.status == Status.easy,
                    onSelected: (on) => store.setPaperStatus(p, on ? Status.easy : Status.none),
                  ),
                  ChoiceChip(
                    label: const Text('Needs review'),
                    selected: p.status == Status.review,
                    onSelected: (on) => store.setPaperStatus(p, on ? Status.review : Status.none),
                  ),
                ]),
              ],
            ),
          ),
        );
      },
    );
  }
}
