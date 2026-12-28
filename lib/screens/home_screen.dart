import 'package:flutter/material.dart';

import '../models.dart';
import '../nav.dart';
import '../storage.dart';
import '../subject_style.dart';
import '../theme.dart';
import '../widgets.dart';
import 'account_section.dart';
import 'history_screen.dart';
import 'settings_screen.dart';
import 'subjects_screen.dart';

void openSettings(BuildContext context) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
}

String _greeting(DateTime now) => now.hour < 12
    ? 'Good morning'
    : now.hour < 17
        ? 'Good afternoon'
        : 'Good evening';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final papers = store.sortedPapers;
    final last = papers.isEmpty ? null : papers.first;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        ColourHeader(
          title: 'Hi, Srishti!',
          subtitle: '${_greeting(DateTime.now())} · ${store.gradeTag}',
          extraBottom: 44,
          trailing: Tooltip(
            message: 'Settings',
            child: Semantics(
              button: true,
              label: 'Settings',
              excludeSemantics: true,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => openSettings(context),
                child: Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFFFE9A8),
                    border: Border.all(color: AppColors.yellow, width: 3),
                  ),
                  child: Text('S', style: displayStyle(20)),
                ),
              ),
            ),
          ),
        ),
        Transform.translate(
          offset: const Offset(0, -44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _MakeBanner(onTap: () => appTab.value = AppTab.make),
                const ReconnectBanner(),
                if (store.apiKey.isEmpty) ...[
                  const SizedBox(height: 10),
                  SoftCard(
                    color: AppColors.yellowSoft,
                    onTap: () => openSettings(context),
                    child: const Row(children: [
                      Icon(Icons.key_rounded, color: Color(0xFF7A4700)),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text('Add your free Gemini key in Settings so the app can read pages and write papers.',
                            style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF7A4700))),
                      ),
                      Icon(Icons.chevron_right_rounded, color: Color(0xFF7A4700)),
                    ]),
                  ),
                ],
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(child: Text('My subjects', style: Theme.of(context).textTheme.titleLarge)),
                  TextButton(onPressed: () => appTab.value = AppTab.subjects, child: const Text('See all')),
                ]),
                const SizedBox(height: 4),
                SubjectGrid(onTap: (s) => openSubject(context, s)),
                if (last != null) ...[
                  const SizedBox(height: 14),
                  _LastPaper(paper: last),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MakeBanner extends StatelessWidget {
  final VoidCallback onTap;
  const _MakeBanner({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0x241E4FD8), blurRadius: 24, offset: Offset(0, 8))],
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(color: AppColors.yellowSoft, borderRadius: BorderRadius.circular(18)),
                child: const Icon(Icons.edit_document, color: Color(0xFFE08A00), size: 34),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Make a practice paper', style: displayStyle(18)),
                  const SizedBox(height: 2),
                  const Text('Questions and an answer key in a minute',
                      style: TextStyle(fontSize: 13, color: AppColors.muted, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppColors.yellow,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: const [BoxShadow(color: AppColors.yellowDeep, offset: Offset(0, 3))],
                    ),
                    child: const Text('Start now', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _LastPaper extends StatelessWidget {
  final Paper paper;
  const _LastPaper({required this.paper});

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      onTap: () => openPaper(paper, answerKey: false),
      child: Row(children: [
        SubjectAvatar(paper.subject),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Last paper · ${formatDate(paper.createdAt)}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted)),
            Text('${paper.subject} · ${paper.chapterNames.join(', ')}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          ]),
        ),
        TextButton(onPressed: () => appTab.value = AppTab.papers, child: const Text('All papers')),
      ]),
    );
  }
}
