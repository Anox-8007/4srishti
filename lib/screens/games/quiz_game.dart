import 'dart:math';

import 'package:flutter/material.dart';

import '../../games.dart';
import '../../models.dart';
import '../../storage.dart';
import '../../theme.dart';
import 'game_frame.dart';

/// Ten tap-the-answer questions, one at a time.
class QuizGame extends StatefulWidget {
  final Chapter chapter;
  final List<QuizItem> items;
  final Random? random;
  const QuizGame({super.key, required this.chapter, required this.items, this.random});

  @override
  State<QuizGame> createState() => _QuizGameState();
}

class _QuizGameState extends State<QuizGame> {
  late List<QuizItem> _items;
  int _index = 0;
  int _correct = 0;
  int? _picked;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _items = List.of(widget.items)..shuffle(widget.random ?? Random());
    _index = 0;
    _correct = 0;
    _picked = null;
    _done = false;
  }

  void _pick(int i) {
    if (_picked != null) return;
    setState(() {
      _picked = i;
      if (i == _items[_index].answer) _correct++;
    });
  }

  Future<void> _next() async {
    if (_index + 1 < _items.length) {
      setState(() {
        _index++;
        _picked = null;
      });
      return;
    }
    final total = _items.length;
    await store.recordGame(
      chapter: widget.chapter,
      stars: _correct,
      perfectQuiz: _correct == total,
      struggled: _correct < (total * 0.6).ceil(),
    );
    if (mounted) setState(() => _done = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_done) {
      final total = _items.length;
      final great = _correct >= (total * 0.8).ceil();
      return GamePage(
        child: GameResult(
          title: _correct == total ? 'Perfect score!' : (great ? 'Super work!' : 'Good try!'),
          message: 'You got $_correct of $total right.${great ? '' : ' Play again to learn the rest.'}',
          stars: _correct,
          onAgain: () => setState(_start),
        ),
      );
    }
    final item = _items[_index];
    final answered = _picked != null;
    final right = _picked == item.answer;
    return GamePage(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GameTopBar(progress: (_index + (answered ? 1 : 0)) / _items.length, stars: _correct),
        const SizedBox(height: 10),
        Text('Question ${_index + 1} of ${_items.length} · ${widget.chapter.name}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF6A3BC4))),
        const SizedBox(height: 10),
        Expanded(
          child: ListView(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
              decoration:
                  BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: cardShadow),
              child: Text(item.question, textAlign: TextAlign.center, style: displayStyle(23)),
            ),
            const SizedBox(height: 14),
            for (final (i, option) in item.options.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _Option(
                  letter: String.fromCharCode(65 + i),
                  text: option,
                  state: !answered
                      ? _OptionState.open
                      : i == item.answer
                          ? _OptionState.right
                          : i == _picked
                              ? _OptionState.wrong
                              : _OptionState.faded,
                  onTap: () => _pick(i),
                ),
              ),
          ]),
        ),
        if (answered)
          AnswerFeedback(
            correct: right,
            title: right ? store.profile.cheer('Great job') : 'Not quite!',
            detail: [
              if (!right) 'The answer is ${item.options[item.answer]}.',
              if (item.explain.isNotEmpty) item.explain,
            ].join(' '),
            buttonLabel: _index + 1 < _items.length ? 'Next question' : 'See my stars',
            onNext: _next,
          ),
      ]),
    );
  }
}

enum _OptionState { open, right, wrong, faded }

class _Option extends StatelessWidget {
  final String letter;
  final String text;
  final _OptionState state;
  final VoidCallback onTap;
  const _Option({required this.letter, required this.text, required this.state, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (state) {
      _OptionState.right => (AppColors.easyBg, goodGreen, AppColors.easyFg),
      _OptionState.wrong => (AppColors.reviewBg, badRed, AppColors.reviewFg),
      _OptionState.faded => (Colors.white, AppColors.line, AppColors.muted),
      _OptionState.open => (Colors.white, AppColors.line, AppColors.ink),
    };
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: border, width: state == _OptionState.open || state == _OptionState.faded ? 2 : 3),
    );
    return Semantics(
      button: true,
      label:
          '$letter, $text${state == _OptionState.right ? ', right answer' : state == _OptionState.wrong ? ', wrong' : ''}',
      excludeSemantics: true,
      child: Material(
        color: bg,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: state == _OptionState.open ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: switch (state) {
                    _OptionState.right => goodGreen,
                    _OptionState.wrong => badRed,
                    _ => const Color(0xFFEEE8FF),
                  },
                  borderRadius: BorderRadius.circular(10),
                ),
                child: switch (state) {
                  _OptionState.right => const Icon(Icons.check_rounded, color: Colors.white, size: 22),
                  _OptionState.wrong => const Icon(Icons.close_rounded, color: Colors.white, size: 22),
                  _ => Text(letter, style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF6A3BC4))),
                },
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: fg))),
            ]),
          ),
        ),
      ),
    );
  }
}
