import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:srishti_papers/games.dart';
import 'package:srishti_papers/models.dart';
import 'package:srishti_papers/screens/games/match_game.dart';
import 'package:srishti_papers/screens/games/quiz_game.dart';
import 'package:srishti_papers/storage.dart';
import 'package:srishti_papers/theme.dart';

Map<String, dynamic> _aiAnswer() => {
      'quiz': [
        {
          'q': 'Which part makes food?',
          'options': ['Root', 'Leaf', 'Stem', 'Flower'],
          'answer': 1,
          'explain': 'Leaves use sunlight.'
        },
        {
          'q': 'Answer given as text',
          'options': ['Yes', 'No'],
          'answer': 'No'
        },
        {
          'q': 'Bad answer index',
          'options': ['Yes', 'No'],
          'answer': 7
        },
        {
          'q': 'Repeated options',
          'options': ['Yes', 'Yes'],
          'answer': 0
        },
        {
          'q': 'Third',
          'options': ['x', 'y', 'z'],
          'answer': 2
        },
      ],
      'cards': [
        {'front': 'Leaf', 'back': 'Makes food'},
        {'front': 'Root', 'back': 'Takes in water'},
        {'front': '', 'back': 'dropped'},
        {'front': 'Stem', 'back': 'Holds the plant up'},
      ],
      'pairs': [
        {'left': 'Cow', 'right': 'Grass'},
        {'left': 'Lion', 'right': 'Meat'},
        {'left': 'Goat', 'right': 'Grass'}, // repeats a right side, so it is dropped
        {'left': 'Bee', 'right': 'Nectar'},
      ],
      'truths': [
        {'statement': 'Plants need water.', 'true': true},
        {'statement': 'Roots make food.', 'true': 'false', 'explain': 'Leaves make food.'},
        {'statement': 'No answer'},
        {'statement': 'The sun gives light.', 'true': true},
      ],
    };

Chapter _chapter() => Chapter(id: 'c1', subject: 'Science', name: 'Plants around us');

void main() {
  test('a game pack keeps only playable items', () {
    final p = GamePack.fromJson(_aiAnswer(), chapterId: 'c1');
    expect(p.quiz.length, 3);
    expect(p.quiz[1].answer, 1); // "No" read as its position
    expect(p.cards.length, 3);
    expect(p.pairs.map((e) => e.left), ['Cow', 'Lion', 'Bee']);
    expect(p.truths.length, 3);
    expect(p.truths[1].isTrue, isFalse);
    expect(p.isPlayable, isTrue);
    final again = GamePack.fromJson(p.toJson());
    expect(again.chapterId, 'c1');
    expect(again.quiz.first.options, ['Root', 'Leaf', 'Stem', 'Flower']);
  });

  test('streak counts days in a row, even before playing today', () {
    final p = PlayProgress(days: ['2026-12-17', '2026-12-18', '2026-12-19']);
    expect(p.streak(DateTime(2026, 12, 19, 18)), 3);
    expect(p.streak(DateTime(2026, 12, 20, 8)), 3); // not played yet today
    expect(p.streak(DateTime(2026, 12, 21, 8)), 0);
    p.record(stars: 4, subject: 'Maths', when: DateTime(2026, 12, 20, 9));
    expect(p.streak(DateTime(2026, 12, 20, 10)), 4);
    expect(p.stars, 4);
  });

  test('stickers come from milestones and subjects played', () {
    final p = PlayProgress(
        stars: 30,
        gamesPlayed: 2,
        perfectQuizzes: 1,
        days: ['2026-12-01', '2026-12-02', '2026-12-03'],
        subjectsPlayed: ['Maths']);
    final ids = earnedStickers(p, DateTime(2026, 12, 20)).map((s) => s.id).toList();
    expect(ids, ['first', 'stars25', 'perfect', 'streak3', 'subject:Maths']);
  });

  group('games', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      store.progress = PlayProgress();
    });

    testWidgets('quiz gives a star for a right answer and tags a hard chapter for review', (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final chapter = _chapter();
      final pack = GamePack.fromJson(_aiAnswer(), chapterId: 'c1');
      await tester.pumpWidget(
          MaterialApp(theme: buildTheme(), home: QuizGame(chapter: chapter, items: pack.quiz, random: Random(1))));

      for (var i = 0; i < pack.quiz.length; i++) {
        final q = pack.quiz.firstWhere((q) => find.text(q.question).evaluate().isNotEmpty);
        // Answer the first right, the rest wrong.
        final pick = i == 0 ? q.answer : (q.answer + 1) % q.options.length;
        await tester.tap(find.text(q.options[pick]));
        await tester.pump();
        await tester.tap(find.text(i + 1 < pack.quiz.length ? 'Next question' : 'See my stars'));
        await tester.pumpAndSettle();
      }
      expect(find.text('You got 1 of 3 right. Play again to learn the rest.'), findsOneWidget);
      expect(store.progress.stars, 1);
      expect(chapter.status, Status.review);
    });

    testWidgets('match the pairs counts a mistake and finishes when all match', (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final pairs = GamePack.fromJson(_aiAnswer(), chapterId: 'c1').pairs;
      await tester.pumpWidget(
          MaterialApp(theme: buildTheme(), home: MatchGame(chapter: _chapter(), pairs: pairs, random: Random(2))));
      await tester.tap(find.text('Cow'));
      await tester.tap(find.text('Meat'));
      await tester.pump(const Duration(seconds: 1));
      for (final p in pairs) {
        await tester.tap(find.text(p.left));
        await tester.tap(find.text(p.right));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.text('All matched!'), findsOneWidget);
      expect(store.progress.stars, pairs.length - 1);
    });
  });
}
