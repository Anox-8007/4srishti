import 'package:flutter/material.dart';

import '../games.dart';
import '../gemini.dart';
import '../models.dart';
import '../nav.dart';
import '../storage.dart';
import '../subject_style.dart';
import '../theme.dart';
import '../widgets.dart';
import 'games/cards_game.dart';
import 'games/game_frame.dart';
import 'games/match_game.dart';
import 'games/quiz_game.dart';
import 'games/truths_game.dart';

/// The Play tab: pick a chapter, then a game made from it.
class PlayScreen extends StatefulWidget {
  const PlayScreen({super.key});

  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> {
  static String? _chapterId; // kept while switching tabs

  static const _games = [
    (Game.quiz, Icons.help_outline_rounded, 'Quick quiz', 'A star per right answer', AppColors.yellow, AppColors.ink),
    (Game.cards, Icons.style_rounded, 'Flashcards', 'Flip and learn words', Color(0xFF4FC3F7), Color(0xFF0B2A3D)),
    (Game.match, Icons.extension_rounded, 'Match the pairs', 'Find the pairs', Color(0xFFFF8A80), Color(0xFF3D0F0B)),
    (Game.truths, Icons.rule_rounded, 'True or false', 'Swipe left or right', Color(0xFF7ED69B), Color(0xFF0E3A1E)),
  ];

  List<Chapter> get _chapters => [for (final s in store.subjects) ...store.chaptersFor(s)];

  Chapter? get _chapter {
    final all = _chapters;
    if (all.isEmpty) return null;
    for (final c in all) {
      if (c.id == _chapterId) return c;
    }
    // Start on a chapter that already has games, so playing costs nothing.
    for (final c in all) {
      if (store.gamePacks.containsKey(c.id)) return c;
    }
    return all.first;
  }

  Future<GamePack?> _packFor(Chapter c, {bool fresh = false}) async {
    final saved = store.gamePacks[c.id];
    if (saved != null && !fresh) return saved;
    final pack = await runWithProgress(
      context,
      'Making games from "${c.name}"… This takes about a minute, and only happens once per chapter.',
      () => Gemini(store.apiKey, store.model).makeGamePack(c, store.gradeTag),
    );
    if (pack != null) await store.saveGamePack(pack);
    return pack;
  }

  Future<void> _play(Game game) async {
    final c = _chapter;
    if (c == null) return;
    final pack = await _packFor(c);
    if (pack == null || !mounted) return;
    final Widget page = switch (game) {
      Game.quiz => QuizGame(chapter: c, items: pack.quiz),
      Game.cards => CardsGame(chapter: c, cards: pack.cards),
      Game.match => MatchGame(chapter: c, pairs: pack.pairs),
      Game.truths => TruthsGame(chapter: c, items: pack.truths),
    };
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  Future<void> _newQuestions() async {
    final c = _chapter;
    if (c == null) return;
    final pack = await _packFor(c, fresh: true);
    if (pack != null && mounted) showMessage(context, 'New games are ready for ${c.name}');
  }

  Future<void> _pickChapter() async {
    final current = _chapter?.id;
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text('Pick a chapter', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 8),
            for (final c in _chapters)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: SubjectAvatar(c.subject),
                title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(c.subject, style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: store.gamePacks.containsKey(c.id)
                    ? const Tooltip(
                        message: 'Games ready',
                        child: Icon(Icons.sports_esports_rounded, color: AppColors.purple),
                      )
                    : null,
                selected: c.id == current,
                onTap: () => Navigator.of(ctx).pop(c.id),
              ),
          ],
        ),
      ),
    );
    if (picked != null) setState(() => _chapterId = picked);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final progress = store.progress;
    final chapter = _chapter;
    final stickers = earnedStickers(progress, now);

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        ColourHeader(
          title: store.profile.cheer("Let's play"),
          subtitle: 'Games made from your own chapters',
          color: AppColors.purple,
          extraBottom: 40,
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(999),
            ),
            child: StarCount(progress.stars, color: Colors.white),
          ),
        ),
        Transform.translate(
          offset: const Offset(0, -40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _StreakCard(progress: progress, today: now),
              const SizedBox(height: 16),
              if (chapter == null)
                SoftCard(
                  onTap: () => appTab.value = AppTab.subjects,
                  child: const Row(children: [
                    Icon(Icons.menu_book_rounded, color: AppColors.purple, size: 30),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text('Add a chapter in Subjects first. The games are made from it.',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    Icon(Icons.chevron_right_rounded, color: AppColors.muted),
                  ]),
                )
              else ...[
                Row(children: [
                  Expanded(child: Text('Pick a game', style: Theme.of(context).textTheme.titleLarge)),
                  _ChapterButton(chapter: chapter, onTap: _pickChapter),
                ]),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.3,
                  children: [
                    for (final (game, icon, title, caption, bg, fg) in _games)
                      _GameTile(icon: icon, title: title, caption: caption, bg: bg, fg: fg, onTap: () => _play(game)),
                  ],
                ),
                if (store.gamePacks.containsKey(chapter.id))
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _newQuestions,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('New questions'),
                    ),
                  ),
              ],
              const SizedBox(height: 10),
              Text('My stickers', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              if (stickers.isEmpty)
                const Text('Finish a game to earn your first sticker!',
                    style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.muted))
              else
                Wrap(spacing: 10, runSpacing: 10, children: [for (final s in stickers) _StickerBadge(s)]),
            ]),
          ),
        ),
      ],
    );
  }
}

class _StreakCard extends StatelessWidget {
  final PlayProgress progress;
  final DateTime today;
  const _StreakCard({required this.progress, required this.today});

  @override
  Widget build(BuildContext context) {
    final streak = progress.streak(today);
    final monday = DateTime(today.year, today.month, today.day).subtract(Duration(days: today.weekday - 1));
    const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final playedToday = progress.playedOn(today);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [BoxShadow(color: Color(0x297B3FE4), blurRadius: 24, offset: Offset(0, 8))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: const Color(0xFFFFE7D6), borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.local_fire_department_rounded, color: Color(0xFFFF7A1A), size: 30),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(streak == 0 ? 'Start a streak!' : '$streak-day streak!', style: displayStyle(18)),
              Text(
                playedToday ? 'You played today. Well done!' : 'Play one game today to keep it going',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.muted),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (var i = 0; i < 7; i++)
            Builder(builder: (context) {
              final day = monday.add(Duration(days: i));
              final played = progress.playedOn(day);
              final isToday = dayKey(day) == dayKey(today);
              return Semantics(
                label: '${labels[i]}, ${played ? 'played' : 'not played'}',
                excludeSemantics: true,
                child: Column(children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: played ? const Color(0xFFFF7A1A) : Colors.white,
                      border: Border.all(
                        width: 2,
                        color: played ? const Color(0xFFFF7A1A) : (isToday ? AppColors.purple : AppColors.line),
                      ),
                    ),
                    child: played ? const Icon(Icons.check_rounded, color: Colors.white, size: 18) : null,
                  ),
                  const SizedBox(height: 3),
                  Text(labels[i], style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.muted)),
                ]),
              );
            }),
        ]),
      ]),
    );
  }
}

class _ChapterButton extends StatelessWidget {
  final Chapter chapter;
  final VoidCallback onTap;
  const _ChapterButton({required this.chapter, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final style = subjectStyle(chapter.subject);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.55),
      child: Material(
        color: style.tint,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                child: Text(
                  '${chapter.subject} · ${chapter.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: style.seed),
                ),
              ),
              Icon(Icons.expand_more_rounded, color: style.seed, size: 20),
            ]),
          ),
        ),
      ),
    );
  }
}

class _GameTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String caption;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;
  const _GameTile({
    required this.icon,
    required this.title,
    required this.caption,
    required this.bg,
    required this.fg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final edge = Color.lerp(bg, Colors.black, 0.18)!;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 4))],
      ),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: fg, size: 32),
              const Spacer(),
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: displayStyle(18, color: fg)),
              Text(
                caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _StickerBadge extends StatelessWidget {
  final Sticker sticker;
  const _StickerBadge(this.sticker);

  @override
  Widget build(BuildContext context) {
    final isSubject = sticker.id.startsWith('subject:');
    final Widget face = isSubject
        ? SubjectAvatar(sticker.symbol, radius: 24)
        : Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: Color(0xFF9A5B00), shape: BoxShape.circle),
            child: Text(sticker.symbol, style: displayStyle(16, color: Colors.white)),
          );
    return Tooltip(
      message: sticker.label,
      child: Semantics(
        label: 'Sticker: ${sticker.label}',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: cardShadow),
          child: ClipOval(child: face),
        ),
      ),
    );
  }
}
