import 'package:flutter/material.dart';

/// Each subject's own colour and symbol, used on chips, the vault and History.
class SubjectStyle {
  final Color seed;
  final IconData? icon;
  final String? glyph; // a letter in the subject's own script, used instead of an icon

  const SubjectStyle(this.seed, {this.icon, this.glyph});

  static final Map<String, ColorScheme> _schemes = {};

  ColorScheme scheme(Brightness brightness) => _schemes.putIfAbsent(
        '${seed.toARGB32()}-${brightness.name}',
        () => ColorScheme.fromSeed(
          seedColor: seed,
          brightness: brightness,
          dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
        ),
      );

  Widget leading(Color color, double size) => glyph != null
      ? Text(glyph!, style: TextStyle(color: color, fontSize: size * 0.9, height: 1, fontWeight: FontWeight.w600))
      : Icon(icon ?? Icons.menu_book_outlined, color: color, size: size);
}

const _known = <String, SubjectStyle>{
  'maths': SubjectStyle(Color(0xFF185FA5), icon: Icons.calculate_outlined),
  'math': SubjectStyle(Color(0xFF185FA5), icon: Icons.calculate_outlined),
  'science': SubjectStyle(Color(0xFF3B6D11), icon: Icons.science_outlined),
  'english': SubjectStyle(Color(0xFF534AB7), icon: Icons.abc),
  'hindi': SubjectStyle(Color(0xFF993C1D), glyph: 'अ'),
  'malayalam': SubjectStyle(Color(0xFF0F6E56), glyph: 'അ'),
  'social studies': SubjectStyle(Color(0xFF854F0B), icon: Icons.public),
  'bahrain history': SubjectStyle(Color(0xFFA32D2D), icon: Icons.account_balance_outlined),
  'ahpl': SubjectStyle(Color(0xFF993556), icon: Icons.auto_awesome_outlined),
  'gk': SubjectStyle(Color(0xFF5E5E5E), icon: Icons.lightbulb_outline),
};

const _spare = <Color>[
  Color(0xFF185FA5),
  Color(0xFF3B6D11),
  Color(0xFF534AB7),
  Color(0xFF993C1D),
  Color(0xFF0F6E56),
  Color(0xFF854F0B),
  Color(0xFFA32D2D),
  Color(0xFF993556),
];

/// Known subjects get fixed styles; a subject added later gets a steady colour
/// worked out from its name.
SubjectStyle subjectStyle(String subject) {
  final key = subject.trim().toLowerCase();
  final known = _known[key];
  if (known != null) return known;
  final hash = key.codeUnits.fold<int>(0, (a, c) => (a * 31 + c) & 0x7fffffff);
  return SubjectStyle(_spare[hash % _spare.length], icon: Icons.menu_book_outlined);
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
    final theme = Theme.of(context);
    final style = subjectStyle(subject);
    final cs = style.scheme(theme.brightness);
    final bg = selected ? cs.primary : cs.primaryContainer;
    final fg = selected ? cs.onPrimary : cs.onPrimaryContainer;
    final shape = StadiumBorder(side: BorderSide(color: cs.primary, width: 1));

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
            padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                style.leading(fg, 18),
                const SizedBox(width: 6),
                Text(
                  subject,
                  style: TextStyle(color: fg, fontWeight: selected ? FontWeight.w600 : FontWeight.w500),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(
                    color: selected ? cs.onPrimary : cs.surface,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: cs.primary),
                  ),
                ),
                if (needsReview) ...[
                  const SizedBox(width: 5),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: theme.colorScheme.error, shape: BoxShape.circle),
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

/// Small round badge in the subject's colour, for lists.
class SubjectAvatar extends StatelessWidget {
  final String subject;
  final double radius;
  const SubjectAvatar(this.subject, {super.key, this.radius = 16});

  @override
  Widget build(BuildContext context) {
    final style = subjectStyle(subject);
    final cs = style.scheme(Theme.of(context).brightness);
    return CircleAvatar(
      radius: radius,
      backgroundColor: cs.primary,
      child: style.leading(cs.onPrimary, radius),
    );
  }
}
