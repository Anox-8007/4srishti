import 'package:flutter/material.dart';

import '../../theme.dart';

const playBackground = Color(0xFFF7F3FF);
const playPurple = AppColors.purple;
const goodGreen = Color(0xFF2F7D4F);
const badRed = Color(0xFFB23A3A);

/// The bar at the top of every game: close, progress and stars so far.
class GameTopBar extends StatelessWidget {
  final double progress; // 0 to 1
  final int stars;
  const GameTopBar({super.key, required this.progress, required this.stars});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      IconButton(
        tooltip: 'Stop playing',
        onPressed: () => Navigator.of(context).maybePop(),
        style: IconButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.muted,
          fixedSize: const Size(44, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        icon: const Icon(Icons.close_rounded),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress.clamp(0, 1),
            minHeight: 14,
            backgroundColor: const Color(0xFFE4DAFB),
            color: playPurple,
          ),
        ),
      ),
      const SizedBox(width: 12),
      StarCount(stars),
    ]);
  }
}

class StarCount extends StatelessWidget {
  final int stars;
  final Color color;
  const StarCount(this.stars, {super.key, this.color = AppColors.ink});

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$stars stars',
        excludeSemantics: true,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.star_rounded, color: AppColors.yellow, size: 26),
          const SizedBox(width: 2),
          Text('$stars', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: color)),
        ]),
      );
}

/// Green or red panel shown after an answer, with the Next button.
class AnswerFeedback extends StatelessWidget {
  final bool correct;
  final String title;
  final String detail;
  final String buttonLabel;
  final VoidCallback onNext;
  const AnswerFeedback({
    super.key,
    required this.correct,
    required this.title,
    required this.detail,
    required this.buttonLabel,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(color: correct ? goodGreen : badRed, borderRadius: BorderRadius.circular(22)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: displayStyle(20, color: Colors.white)),
          if (detail.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(detail, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white)),
          ],
          const SizedBox(height: 10),
          FilledButton(
            autofocus: true,
            onPressed: onNext,
            child: Text(buttonLabel),
          ),
        ]),
      ),
    );
  }
}

/// The end of a game: stars won, a cheer, and Play again or Done.
class GameResult extends StatelessWidget {
  final String title;
  final String message;
  final int stars;
  final VoidCallback onAgain;
  const GameResult({super.key, required this.title, required this.message, required this.stars, required this.onAgain});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 120,
            height: 120,
            decoration: const BoxDecoration(color: AppColors.yellowSoft, shape: BoxShape.circle),
            child: const Icon(Icons.emoji_events_rounded, size: 72, color: Color(0xFFE08A00)),
          ),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: displayStyle(30)),
          const SizedBox(height: 6),
          Text(message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.muted)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration:
                BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999), boxShadow: cardShadow),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.star_rounded, color: AppColors.yellow, size: 30),
              const SizedBox(width: 6),
              Text('+$stars stars', style: displayStyle(22)),
            ]),
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: onAgain, child: const Text('Play again')),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
              child: const Text('Done'),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Shared page for each game: purple-tinted background and safe padding.
class GamePage extends StatelessWidget {
  final Widget child;
  const GamePage({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: playBackground,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 16), child: child),
            ),
          ),
        ),
      );
}
