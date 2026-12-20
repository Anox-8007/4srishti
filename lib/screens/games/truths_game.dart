import 'dart:math';

import 'package:flutter/material.dart';

import '../../games.dart';
import '../../models.dart';
import '../../storage.dart';
import '../../theme.dart';
import 'game_frame.dart';

/// True or false: tap a button, or swipe the card right for true and left for false.
class TruthsGame extends StatefulWidget {
  final Chapter chapter;
  final List<TrueFalse> items;
  final Random? random;
  const TruthsGame({super.key, required this.chapter, required this.items, this.random});

  @override
  State<TruthsGame> createState() => _TruthsGameState();
}

class _TruthsGameState extends State<TruthsGame> {
  late List<TrueFalse> _items;
  int _index = 0;
  int _correct = 0;
  bool? _said;
  double _drag = 0;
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
    _said = null;
    _drag = 0;
    _done = false;
  }

  void _answer(bool saysTrue) {
    if (_said != null) return;
    setState(() {
      _said = saysTrue;
      _drag = 0;
      if (saysTrue == _items[_index].isTrue) _correct++;
    });
  }

  Future<void> _next() async {
    if (_index + 1 < _items.length) {
      setState(() {
        _index++;
        _said = null;
      });
      return;
    }
    await store.recordGame(chapter: widget.chapter, stars: _correct);
    if (mounted) setState(() => _done = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return GamePage(
        child: GameResult(
          title: _correct >= (_items.length * 0.8).ceil() ? 'Super work!' : 'Good try!',
          message: 'You got $_correct of ${_items.length} right.',
          stars: _correct,
          onAgain: () => setState(_start),
        ),
      );
    }
    final item = _items[_index];
    final answered = _said != null;
    final right = _said == item.isTrue;
    final tilt = (_drag / 600).clamp(-0.12, 0.12);
    final leaning = _drag > 40 ? true : (_drag < -40 ? false : null);

    return GamePage(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GameTopBar(progress: (_index + (answered ? 1 : 0)) / _items.length, stars: _correct),
        const SizedBox(height: 10),
        Text('True or false? ${_index + 1} of ${_items.length}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF6A3BC4))),
        const SizedBox(height: 10),
        Expanded(
          child: Center(
            child: GestureDetector(
              onHorizontalDragUpdate: answered ? null : (d) => setState(() => _drag += d.delta.dx),
              onHorizontalDragEnd: answered
                  ? null
                  : (d) {
                      final v = d.primaryVelocity ?? 0;
                      if (_drag > 90 || v > 600) {
                        _answer(true);
                      } else if (_drag < -90 || v < -600) {
                        _answer(false);
                      } else {
                        setState(() => _drag = 0);
                      }
                    },
              child: Transform.translate(
                offset: Offset(_drag, 0),
                child: Transform.rotate(
                  angle: tilt,
                  child: Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(minHeight: 220),
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: cardShadow,
                      border: Border.all(
                        width: 3,
                        color: answered
                            ? (right ? goodGreen : badRed)
                            : leaning == true
                                ? goodGreen
                                : leaning == false
                                    ? badRed
                                    : Colors.transparent,
                      ),
                    ),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.lightbulb_rounded, color: AppColors.yellow, size: 40),
                      const SizedBox(height: 12),
                      Text(item.statement, textAlign: TextAlign.center, style: displayStyle(24)),
                      if (!answered) ...[
                        const SizedBox(height: 14),
                        const Text('Swipe right for true, left for false',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted)),
                      ],
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (answered)
          AnswerFeedback(
            correct: right,
            title: right ? 'You got it!' : 'Oops!',
            detail: [
              'It is ${item.isTrue ? 'true' : 'false'}.',
              if (item.explain.isNotEmpty) item.explain,
            ].join(' '),
            buttonLabel: _index + 1 < _items.length ? 'Next' : 'See my stars',
            onNext: _next,
          )
        else
          Row(children: [
            Expanded(
                child:
                    _BigChoice(label: 'False', icon: Icons.close_rounded, color: badRed, onTap: () => _answer(false))),
            const SizedBox(width: 12),
            Expanded(
                child:
                    _BigChoice(label: 'True', icon: Icons.check_rounded, color: goodGreen, onTap: () => _answer(true))),
          ]),
      ]),
    );
  }
}

class _BigChoice extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _BigChoice({required this.label, required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) => FilledButton.icon(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(64),
          textStyle: const TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w800, fontSize: 20),
        ),
        icon: Icon(icon, size: 28),
        label: Text(label),
      );
}
