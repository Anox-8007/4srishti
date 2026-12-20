import 'dart:math';

import 'package:flutter/material.dart';

import '../../games.dart';
import '../../models.dart';
import '../../storage.dart';
import '../../theme.dart';
import 'game_frame.dart';

/// Flip cards: tap to see the back, then mark it "I knew it" or "Still learning".
/// Cards still being learnt come round again until all are known.
class CardsGame extends StatefulWidget {
  final Chapter chapter;
  final List<FlashCard> cards;
  final Random? random;
  const CardsGame({super.key, required this.chapter, required this.cards, this.random});

  static const stars = 5;

  @override
  State<CardsGame> createState() => _CardsGameState();
}

class _CardsGameState extends State<CardsGame> {
  late List<FlashCard> _queue;
  int _known = 0;
  bool _flipped = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _queue = List.of(widget.cards)..shuffle(widget.random ?? Random());
    _known = 0;
    _flipped = false;
    _done = false;
  }

  Future<void> _mark(bool knew) async {
    final card = _queue.removeAt(0);
    if (knew) {
      _known++;
    } else {
      _queue.add(card); // see it again later
    }
    if (_queue.isEmpty) {
      await store.recordGame(chapter: widget.chapter, stars: CardsGame.stars);
      if (mounted) setState(() => _done = true);
      return;
    }
    setState(() => _flipped = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return GamePage(
        child: GameResult(
          title: 'All cards learnt!',
          message: 'You know all ${widget.cards.length} cards from ${widget.chapter.name}.',
          stars: CardsGame.stars,
          onAgain: () => setState(_start),
        ),
      );
    }
    final card = _queue.first;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return GamePage(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GameTopBar(progress: _known / widget.cards.length, stars: _known),
        const SizedBox(height: 10),
        Text('Flashcards · $_known of ${widget.cards.length} known',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF6A3BC4))),
        const SizedBox(height: 10),
        Expanded(
          child: Center(
            child: Semantics(
              button: true,
              label: _flipped ? 'Back of card: ${card.back}' : 'Front of card: ${card.front}. Tap to flip.',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => setState(() => _flipped = !_flipped),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: _flipped ? 1 : 0),
                  duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 350),
                  builder: (context, t, _) {
                    final showBack = t >= 0.5;
                    final angle = t * pi;
                    return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.001)
                        ..rotateY(angle),
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()..rotateY(showBack ? pi : 0),
                        child: _Face(
                          text: showBack ? card.back : card.front,
                          back: showBack,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (!_flipped)
          FilledButton.icon(
            onPressed: () => setState(() => _flipped = true),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            icon: const Icon(Icons.flip_rounded),
            label: const Text('Flip the card'),
          )
        else
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => _mark(false),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                child: const Text('Still learning'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: () => _mark(true),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  backgroundColor: goodGreen,
                  foregroundColor: Colors.white,
                ),
                child: const Text('I knew it!'),
              ),
            ),
          ]),
      ]),
    );
  }
}

class _Face extends StatelessWidget {
  final String text;
  final bool back;
  const _Face({required this.text, required this.back});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 260),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: back ? const Color(0xFF4FC3F7) : Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: cardShadow,
      ),
      child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(back ? Icons.lightbulb_rounded : Icons.style_rounded,
            color: back ? const Color(0xFF0B2A3D) : const Color(0xFF2A9CD0), size: 36),
        const SizedBox(height: 14),
        Text(text,
            textAlign: TextAlign.center,
            style: displayStyle(back ? 22 : 30, color: back ? const Color(0xFF0B2A3D) : AppColors.ink)),
        const SizedBox(height: 10),
        Text(back ? 'Did you know it?' : 'Tap to flip',
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700, color: back ? const Color(0xFF0B2A3D) : AppColors.muted)),
      ]),
    );
  }
}
