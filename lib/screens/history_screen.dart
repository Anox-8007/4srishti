import 'package:flutter/material.dart';

import '../models.dart';
import '../pdf/output.dart';
import '../pdf/paper_html.dart';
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
