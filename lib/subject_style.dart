import 'package:flutter/material.dart';

import 'theme.dart';

/// Each subject's own colour, soft tint and symbol, used on tiles, chips and cards.
class SubjectStyle {
  final Color seed; // the strong colour, for icon tiles and selected chips
  final Color tint; // the pastel background for tiles
  final IconData? icon;
  final String? glyph; // a letter in the subject's own script, used instead of an icon

  const SubjectStyle(this.seed, this.tint, {this.icon, this.glyph});

  Widget leading(Color color, double size) => glyph != null
      ? Text(glyph!,
          style: TextStyle(
              fontFamily: displayFont, color: color, fontSize: size * 0.95, height: 1.1, fontWeight: FontWeight.w800))
      : Icon(icon ?? Icons.menu_book_rounded, color: color, size: size);
}

const _known = <String, SubjectStyle>{
  'maths': SubjectStyle(Color(0xFF1E5BC6), Color(0xFFE3EDFF), icon: Icons.calculate_rounded),
  'math': SubjectStyle(Color(0xFF1E5BC6), Color(0xFFE3EDFF), icon: Icons.calculate_rounded),
  'science': SubjectStyle(Color(0xFF2F7D4F), Color(0xFFE2F5E8), icon: Icons.eco_rounded),
  'english': SubjectStyle(Color(0xFF5B45C2), Color(0xFFEEE8FF), icon: Icons.abc_rounded),
  'hindi': SubjectStyle(Color(0xFFB4461F), Color(0xFFFFE9DF), glyph: 'अ'),
  'malayalam': SubjectStyle(Color(0xFF0F7563), Color(0xFFDDF4F0), glyph: 'അ'),
  'social studies': SubjectStyle(Color(0xFF9A5B00), Color(0xFFFFF1D6), icon: Icons.public_rounded),
  'bahrain history': SubjectStyle(Color(0xFFB23A3A), Color(0xFFFFE3E3), icon: Icons.account_balance_rounded),
  'ahpl': SubjectStyle(Color(0xFFA8326E), Color(0xFFFCE6F1), icon: Icons.auto_awesome_rounded),
  'gk': SubjectStyle(Color(0xFF4D5670), Color(0xFFECEEF4), icon: Icons.lightbulb_rounded),
};

const _spare = <SubjectStyle>[
  SubjectStyle(Color(0xFF1E5BC6), Color(0xFFE3EDFF)),
  SubjectStyle(Color(0xFF2F7D4F), Color(0xFFE2F5E8)),
  SubjectStyle(Color(0xFF5B45C2), Color(0xFFEEE8FF)),
  SubjectStyle(Color(0xFFB4461F), Color(0xFFFFE9DF)),
  SubjectStyle(Color(0xFF0F7563), Color(0xFFDDF4F0)),
  SubjectStyle(Color(0xFF9A5B00), Color(0xFFFFF1D6)),
  SubjectStyle(Color(0xFFB23A3A), Color(0xFFFFE3E3)),
  SubjectStyle(Color(0xFFA8326E), Color(0xFFFCE6F1)),
];

/// Known subjects get fixed styles; a subject added later gets a steady colour
/// worked out from its name.
SubjectStyle subjectStyle(String subject) {
  final key = subject.trim().toLowerCase();
  final known = _known[key];
  if (known != null) return known;
  final hash = key.codeUnits.fold<int>(0, (a, c) => (a * 31 + c) & 0x7fffffff);
  return _spare[hash % _spare.length];
}

/// Colour pill for picking a subject, with the number of saved chapters and a
/// red dot when any chapter is tagged "Needs review".
class SubjectChip extends StatelessWidget {
  final String subject;
  final bool selected;
  final int count;
  final bool needsReview;
  final VoidCallback onTap;

  const SubjectChip({
    super.key,
    required this.subject,
    required this.selected,
    required this.count,
    required this.needsReview,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final style = subjectStyle(subject);
    final bg = selected ? style.seed : style.tint;
    final fg = selected ? Colors.white : style.seed;
    const shape = StadiumBorder();

    return Semantics(
      button: true,
      selected: selected,
      label: '$subject, $count chapter${count == 1 ? '' : 's'}${needsReview ? ', needs review' : ''}',
      excludeSemantics: true,
      child: Material(
        color: bg,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                style.leading(fg, 18),
                const SizedBox(width: 6),
                Text(subject, style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 14)),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(
                    color: selected ? Colors.white : Colors.white.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text('$count', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: style.seed)),
                ),
                if (needsReview) ...[
                  const SizedBox(width: 5),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(color: AppColors.reviewFg, shape: BoxShape.circle),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Rounded square badge in the subject's colour, for lists and cards.
class SubjectAvatar extends StatelessWidget {
  final String subject;
  final double radius;
  const SubjectAvatar(this.subject, {super.key, this.radius = 20});

  @override
  Widget build(BuildContext context) {
    final style = subjectStyle(subject);
    final size = radius * 2;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: style.seed, borderRadius: BorderRadius.circular(size * 0.3)),
      child: style.leading(Colors.white, radius * 1.05),
    );
  }
}

/// Big pastel tile for the subject grid on Home and in Subjects.
class SubjectTile extends StatelessWidget {
  final String subject;
  final String caption;
  final bool needsReview;
  final VoidCallback onTap;
  const SubjectTile(
      {super.key, required this.subject, required this.caption, required this.onTap, this.needsReview = false});

  @override
  Widget build(BuildContext context) {
    final style = subjectStyle(subject);
    return Semantics(
      button: true,
      label: '$subject, $caption${needsReview ? ', needs review' : ''}',
      excludeSemantics: true,
      child: Material(
        color: style.tint,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(clipBehavior: Clip.none, children: [
                  SubjectAvatar(subject, radius: 22),
                  if (needsReview)
                    Positioned(
                      right: -3,
                      top: -3,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: AppColors.reviewFg,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                ]),
                const SizedBox(height: 6),
                Flexible(
                  child: Text(subject,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13, height: 1.15, color: AppColors.ink)),
                ),
                const SizedBox(height: 2),
                Text(caption,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF4A5272))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
