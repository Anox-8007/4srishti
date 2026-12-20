/// Games made from a chapter, and the child's stars, streak and stickers.
library;

import 'models.dart';

class QuizItem {
  final String question;
  final List<String> options;
  final int answer; // index into options
  final String explain;
  const QuizItem({required this.question, required this.options, required this.answer, this.explain = ''});

  Map<String, dynamic> toJson() => {'q': question, 'options': options, 'answer': answer, 'explain': explain};

  /// Null when the item can't be played (too few options or a bad answer).
  static QuizItem? tryParse(dynamic v) {
    if (v is! Map) return null;
    final q = toStr(v['q']).trim();
    final options = strList(v['options']).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    var answer = toInt(v['answer'], -1);
    // The AI sometimes gives the answer as text instead of its position.
    if (answer < 0 || answer >= options.length) answer = options.indexOf(toStr(v['answer']).trim());
    if (q.isEmpty || options.length < 2 || options.length > 4 || answer < 0) return null;
    if (options.toSet().length != options.length) return null;
    return QuizItem(question: q, options: options, answer: answer, explain: toStr(v['explain']).trim());
  }
}

class FlashCard {
  final String front;
  final String back;
  const FlashCard(this.front, this.back);

  Map<String, dynamic> toJson() => {'front': front, 'back': back};

  static FlashCard? tryParse(dynamic v) {
    if (v is! Map) return null;
    final f = toStr(v['front']).trim();
    final b = toStr(v['back']).trim();
    return f.isEmpty || b.isEmpty ? null : FlashCard(f, b);
  }
}

class MatchPair {
  final String left;
  final String right;
  const MatchPair(this.left, this.right);

  Map<String, dynamic> toJson() => {'left': left, 'right': right};

  static MatchPair? tryParse(dynamic v) {
    if (v is! Map) return null;
    final l = toStr(v['left']).trim();
    final r = toStr(v['right']).trim();
    return l.isEmpty || r.isEmpty ? null : MatchPair(l, r);
  }
}

class TrueFalse {
  final String statement;
  final bool isTrue;
  final String explain;
  const TrueFalse(this.statement, this.isTrue, [this.explain = '']);

  Map<String, dynamic> toJson() => {'statement': statement, 'true': isTrue, 'explain': explain};

  static TrueFalse? tryParse(dynamic v) {
    if (v is! Map) return null;
    final s = toStr(v['statement']).trim();
    final t = v['true'];
    final isTrue = t == true || toStr(t).toLowerCase() == 'true';
    final isFalse = t == false || toStr(t).toLowerCase() == 'false';
    if (s.isEmpty || (!isTrue && !isFalse)) return null;
    return TrueFalse(s, isTrue, toStr(v['explain']).trim());
  }
}

/// Every game for one chapter, made once by the AI and kept on the device,
/// so replaying costs nothing.
class GamePack {
  final String chapterId;
  final List<QuizItem> quiz;
  final List<FlashCard> cards;
  final List<MatchPair> pairs;
  final List<TrueFalse> truths;
  final DateTime createdAt;

  GamePack({
    required this.chapterId,
    this.quiz = const [],
    this.cards = const [],
    this.pairs = const [],
    this.truths = const [],
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  bool get isPlayable => quiz.length >= 3 && cards.length >= 3 && pairs.length >= 3 && truths.length >= 3;

  Map<String, dynamic> toJson() => {
        'chapterId': chapterId,
        'quiz': quiz.map((e) => e.toJson()).toList(),
        'cards': cards.map((e) => e.toJson()).toList(),
        'pairs': pairs.map((e) => e.toJson()).toList(),
        'truths': truths.map((e) => e.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
      };

  /// Reads a pack from storage or from the AI, dropping any item that
  /// can't be played rather than failing the whole pack.
  factory GamePack.fromJson(Map<String, dynamic> j, {String? chapterId}) {
    List<T> items<T>(dynamic v, T? Function(dynamic) parse, int max) =>
        (v is List ? v : const []).map(parse).whereType<T>().take(max).toList();
    final pairs = items(j['pairs'], MatchPair.tryParse, 6);
    // Matching needs every left and right to be different.
    final seen = <String>{};
    final cleanPairs = [
      for (final p in pairs)
        if (seen.add('L:${p.left}') && seen.add('R:${p.right}')) p
    ];
    return GamePack(
      chapterId: chapterId ?? toStr(j['chapterId']),
      quiz: items(j['quiz'], QuizItem.tryParse, 10),
      cards: items(j['cards'], FlashCard.tryParse, 12),
      pairs: cleanPairs,
      truths: items(j['truths'], TrueFalse.tryParse, 10),
      createdAt: j['createdAt'] == null ? null : toDate(j['createdAt']),
    );
  }
}

enum Game { quiz, cards, match, truths }

/// Stars, the days played and a few counts, for the streak and stickers.
class PlayProgress {
  int stars;
  List<String> days; // yyyy-mm-dd, one per day played
  int gamesPlayed;
  int perfectQuizzes;
  List<String> subjectsPlayed;

  PlayProgress({
    this.stars = 0,
    List<String>? days,
    this.gamesPlayed = 0,
    this.perfectQuizzes = 0,
    List<String>? subjectsPlayed,
  })  : days = days ?? <String>[],
        subjectsPlayed = subjectsPlayed ?? <String>[];

  Map<String, dynamic> toJson() => {
        'stars': stars,
        'days': days,
        'gamesPlayed': gamesPlayed,
        'perfectQuizzes': perfectQuizzes,
        'subjectsPlayed': subjectsPlayed,
      };

  factory PlayProgress.fromJson(Map<String, dynamic> j) => PlayProgress(
        stars: toInt(j['stars']),
        days: strList(j['days']),
        gamesPlayed: toInt(j['gamesPlayed']),
        perfectQuizzes: toInt(j['perfectQuizzes']),
        subjectsPlayed: strList(j['subjectsPlayed']),
      );

  /// Records one finished game.
  void record({required int stars, required String subject, required DateTime when, bool perfectQuiz = false}) {
    this.stars += stars;
    gamesPlayed++;
    if (perfectQuiz) perfectQuizzes++;
    final d = dayKey(when);
    if (!days.contains(d)) days.add(d);
    if (!subjectsPlayed.contains(subject)) subjectsPlayed.add(subject);
  }

  bool playedOn(DateTime day) => days.contains(dayKey(day));

  /// Days in a row with a game, ending today, or yesterday if today has no
  /// game yet (so the streak doesn't look lost in the morning).
  int streak(DateTime today) {
    var day = DateTime(today.year, today.month, today.day);
    if (!playedOn(day)) day = day.subtract(const Duration(days: 1));
    var n = 0;
    while (playedOn(day)) {
      n++;
      day = day.subtract(const Duration(days: 1));
    }
    return n;
  }
}

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class Sticker {
  final String id;
  final String label;
  final String symbol;
  const Sticker(this.id, this.label, this.symbol);
}

/// Stickers earned so far, in the order they can be earned.
List<Sticker> earnedStickers(PlayProgress p, DateTime today) {
  final best = _bestStreak(p);
  return [
    if (p.gamesPlayed >= 1) const Sticker('first', 'First game', '1'),
    if (p.stars >= 25) const Sticker('stars25', '25 stars', '25'),
    if (p.stars >= 100) const Sticker('stars100', '100 stars', '100'),
    if (p.perfectQuizzes >= 1) const Sticker('perfect', 'Perfect quiz', '10'),
    if (best >= 3) const Sticker('streak3', '3-day streak', '3d'),
    if (best >= 7) const Sticker('streak7', '7-day streak', '7d'),
    if (p.gamesPlayed >= 20) const Sticker('games20', '20 games', '20'),
    for (final s in p.subjectsPlayed) Sticker('subject:$s', s, s),
  ];
}

int _bestStreak(PlayProgress p) {
  final days = p.days.map((d) => DateTime.tryParse(d)).whereType<DateTime>().toList()..sort();
  var best = 0, run = 0;
  DateTime? prev;
  for (final d in days) {
    run = prev != null && d.difference(prev).inDays == 1 ? run + 1 : 1;
    if (run > best) best = run;
    prev = d;
  }
  return best;
}
