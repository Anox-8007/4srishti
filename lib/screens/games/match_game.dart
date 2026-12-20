import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../games.dart';
import '../../models.dart';
import '../../storage.dart';
import '../../theme.dart';
import 'game_frame.dart';

/// Match the pairs: tap one on the left, then the one on the right that goes with it.
class MatchGame extends StatefulWidget {
  final Chapter chapter;
  final List<MatchPair> pairs;
  final Random? random;
  const MatchGame({super.key, required this.chapter, required this.pairs, this.random});

  @override
  State<MatchGame> createState() => _MatchGameState();
}

class _MatchGameState extends State<MatchGame> {
  late List<int> _leftOrder;
  late List<int> _rightOrder;
  final Set<int> _matched = {};
  int? _left;
  int? _right;
  int? _wrongLeft;
  int? _wrongRight;
  int _mistakes = 0;
  bool _done = false;
  Timer? _clearWrong;

  int get _stars => max(1, widget.pairs.length - _mistakes);

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _clearWrong?.cancel();
    super.dispose();
  }

  void _start() {
    final r = widget.random ?? Random();
    _leftOrder = List.generate(widget.pairs.length, (i) => i)..shuffle(r);
    _rightOrder = List.generate(widget.pairs.length, (i) => i)..shuffle(r);
    _matched.clear();
    _left = _right = _wrongLeft = _wrongRight = null;
    _mistakes = 0;
    _done = false;
  }

  void _tapLeft(int i) => setState(() {
        _left = i;
        _check();
      });

  void _tapRight(int i) => setState(() {
        _right = i;
        _check();
      });

  void _check() {
    final l = _left, r = _right;
    if (l == null || r == null) return;
    if (l == r) {
      _matched.add(l);
      if (_matched.length == widget.pairs.length) _finish();
    } else {
      _mistakes++;
      _wrongLeft = l;
      _wrongRight = r;
      _clearWrong?.cancel();
      _clearWrong = Timer(const Duration(milliseconds: 700), () {
        if (mounted) setState(() => _wrongLeft = _wrongRight = null);
      });
    }
    _left = _right = null;
  }

  Future<void> _finish() async {
    await store.recordGame(chapter: widget.chapter, stars: _stars);
    if (mounted) setState(() => _done = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return GamePage(
        child: GameResult(
          title: _mistakes == 0 ? 'No mistakes!' : 'All matched!',
          message: _mistakes == 0
              ? 'You matched every pair first time.'
              : 'You matched every pair with ${_mistakes == 1 ? '1 mistake' : '$_mistakes mistakes'}.',
          stars: _stars,
          onAgain: () => setState(_start),
        ),
      );
    }
    final pairs = widget.pairs;
    return GamePage(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GameTopBar(progress: _matched.length / pairs.length, stars: _matched.length),
        const SizedBox(height: 10),
        const Text('Match the pairs: tap two that go together',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF6A3BC4))),
        const SizedBox(height: 12),
        Expanded(
          child: SingleChildScrollView(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(children: [
                  for (final i in _leftOrder)
                    _Tile(
                      text: pairs[i].left,
                      state: _matched.contains(i)
                          ? _TileState.matched
                          : _wrongLeft == i
                              ? _TileState.wrong
                              : _left == i
                                  ? _TileState.picked
                                  : _TileState.open,
                      color: const Color(0xFFFFE3E0),
                      onTap: () => _tapLeft(i),
                    ),
                ]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(children: [
                  for (final i in _rightOrder)
                    _Tile(
                      text: pairs[i].right,
                      state: _matched.contains(i)
                          ? _TileState.matched
                          : _wrongRight == i
                              ? _TileState.wrong
                              : _right == i
                                  ? _TileState.picked
                                  : _TileState.open,
                      color: const Color(0xFFE0F4FF),
                      onTap: () => _tapRight(i),
                    ),
                ]),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

enum _TileState { open, picked, wrong, matched }

class _Tile extends StatelessWidget {
  final String text;
  final _TileState state;
  final Color color;
  final VoidCallback onTap;
  const _Tile({required this.text, required this.state, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (state) {
      _TileState.matched => (AppColors.easyBg, goodGreen, AppColors.easyFg),
      _TileState.wrong => (AppColors.reviewBg, badRed, AppColors.reviewFg),
      _TileState.picked => (Colors.white, playPurple, AppColors.ink),
      _TileState.open => (color, Colors.transparent, AppColors.ink),
    };
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: border, width: 3));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        selected: state == _TileState.picked,
        label: '$text${state == _TileState.matched ? ', matched' : ''}',
        excludeSemantics: true,
        child: Material(
          color: bg,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: state == _TileState.matched ? null : onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (state == _TileState.matched) ...[
                  const Icon(Icons.check_circle_rounded, color: goodGreen, size: 20),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(text,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: fg)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
