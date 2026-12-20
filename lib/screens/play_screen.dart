import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets.dart';

/// The Play tab. The games come in the next update; for now it shows what's coming.
class PlayScreen extends StatelessWidget {
  const PlayScreen({super.key});

  static const _games = [
    (Icons.help_outline_rounded, 'Quick quiz', '10 questions, win 3 stars', AppColors.yellow, Color(0xFF1B2240)),
    (Icons.style_rounded, 'Flashcards', 'Flip and learn words', Color(0xFF4FC3F7), Color(0xFF0B2A3D)),
    (Icons.extension_rounded, 'Match the pairs', 'A memory game', Color(0xFFFF8A80), Color(0xFF3D0F0B)),
    (Icons.rule_rounded, 'True or false', 'Swipe left or right', Color(0xFF7ED69B), Color(0xFF0E3A1E)),
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        const ColourHeader(
          title: "Let's play!",
          subtitle: 'Games made from your own chapters',
          color: AppColors.purple,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SoftCard(
              color: Color(0xFFEFE7FF),
              child: Row(children: [
                Icon(Icons.celebration_rounded, color: AppColors.purple, size: 30),
                SizedBox(width: 12),
                Expanded(
                  child: Text('Games are coming in the next update. Stars, streaks and stickers too!',
                      style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF4A2398))),
                ),
              ]),
            ),
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: 150 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6),
              children: [
                for (final (icon, title, caption, bg, fg) in _games)
                  Opacity(
                    opacity: 0.75,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(22)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Icon(icon, color: fg, size: 32),
                        const Spacer(),
                        Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: displayStyle(18, color: fg)),
                        Text(caption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
                      ]),
                    ),
                  ),
              ],
            ),
          ]),
        ),
      ],
    );
  }
}
