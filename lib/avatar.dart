import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'profile.dart';
import 'theme.dart';

/// Background, border and letter colour, chosen by [ChildProfile.colour].
const avatarColours = <(String, Color, Color, Color)>[
  ('Yellow', Color(0xFFFFE9A8), AppColors.yellow, AppColors.ink),
  ('Blue', Color(0xFFCFE0FF), Color(0xFF6E9BFF), Color(0xFF173B9E)),
  ('Pink', Color(0xFFFFD3E6), Color(0xFFF27FB2), Color(0xFF8E1F57)),
  ('Green', Color(0xFFCDF0D8), Color(0xFF5DBE80), Color(0xFF1F5E39)),
  ('Purple', Color(0xFFE3D7FF), Color(0xFFA47BF0), Color(0xFF4F2A9E)),
  ('Orange', Color(0xFFFFDCC2), Color(0xFFFF9A52), Color(0xFF8A3B00)),
];

const _characterBackground = <String, Color>{
  'cat': Color(0xFFCFE0FF),
  'panda': Color(0xFFCDF0D8),
  'lion': Color(0xFFFFE9A8),
  'bunny': Color(0xFFFFD3E6),
  'owl': Color(0xFFE3D7FF),
  'robot': Color(0xFFFFDCC2),
};

/// The child's round picture: a character, or the first letter of the name.
class ChildAvatar extends StatelessWidget {
  final ChildProfile child;
  final double size;
  const ChildAvatar(this.child, {super.key, this.size = 48});

  @override
  Widget build(BuildContext context) {
    final (_, background, border, ink) = avatarColours[child.colour.abs() % avatarColours.length];
    final character = child.avatar != letterAvatar;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: character ? _characterBackground[child.avatar] : background,
      ),
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: character ? AppColors.yellow : border, width: size / 16),
      ),
      child: character
          ? CustomPaint(size: Size.square(size), painter: _CharacterPainter(child.avatar))
          : child.letter.isEmpty
              ? Icon(Icons.person_rounded, size: size * 0.6, color: ink)
              : Text(child.letter,
                  textScaler: TextScaler.noScaling, style: displayStyle(size * 0.44, color: ink)),
    );
  }
}

/// Picks a character, or the letter and its colour. Used in setup and Settings.
class AvatarPicker extends StatelessWidget {
  final ChildProfile child;
  final ValueChanged<ChildProfile> onChanged;
  const AvatarPicker({super.key, required this.child, required this.onChanged});

  Widget _choice({required String label, required bool selected, required VoidCallback onTap, required Widget child}) =>
      Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: selected ? AppColors.blue : Colors.transparent, width: 3),
            ),
            child: child,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final letter = child.avatar == letterAvatar;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
        _choice(
          label: 'First letter',
          selected: letter,
          onTap: () => onChanged(child.copyWith(avatar: letterAvatar)),
          child: ChildAvatar(child.copyWith(avatar: letterAvatar), size: 56),
        ),
        for (final name in avatarCharacters)
          _choice(
            label: '${name[0].toUpperCase()}${name.substring(1)}',
            selected: child.avatar == name,
            onTap: () => onChanged(child.copyWith(avatar: name)),
            child: ChildAvatar(child.copyWith(avatar: name), size: 56),
          ),
      ]),
      if (letter) ...[
        const SizedBox(height: 10),
        const Text('Letter colour',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.muted)),
        const SizedBox(height: 4),
        Wrap(alignment: WrapAlignment.center, spacing: 2, children: [
          for (final (i, (name, background, border, _)) in avatarColours.indexed)
            _choice(
              label: name,
              selected: child.colour == i,
              onTap: () => onChanged(child.copyWith(colour: i)),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: background,
                  border: Border.all(color: border, width: 3),
                ),
              ),
            ),
        ]),
      ],
    ]);
  }
}

/// Draws a character's face on a 100 × 100 grid.
class _CharacterPainter extends CustomPainter {
  final String name;
  const _CharacterPainter(this.name);

  static const _dark = Color(0xFF2B2F45);
  static const _blush = Color(0x66FF6F91);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 100);
    void circle(double x, double y, double r, Color c) => canvas.drawCircle(Offset(x, y), r, Paint()..color = c);
    void oval(double x, double y, double w, double h, Color c) =>
        canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h), Paint()..color = c);
    void box(double x, double y, double w, double h, double r, Color c) => canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: w, height: h), Radius.circular(r)),
        Paint()..color = c);
    void shape(List<double> p, Color c) {
      final path = Path()..moveTo(p[0], p[1]);
      for (var i = 2; i < p.length; i += 2) {
        path.lineTo(p[i], p[i + 1]);
      }
      canvas.drawPath(
          path..close(),
          Paint()
            ..color = c
            ..strokeJoin = StrokeJoin.round);
    }

    void line(double x1, double y1, double x2, double y2, [Color c = _dark, double w = 2]) => canvas.drawLine(
        Offset(x1, y1),
        Offset(x2, y2),
        Paint()
          ..color = c
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round);
    void smile(double x, double y, double w, [Color c = _dark]) => canvas.drawArc(
        Rect.fromCenter(center: Offset(x, y), width: w, height: w * 0.8),
        0.25,
        math.pi - 0.5,
        false,
        Paint()
          ..color = c
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round);
    void eye(double x, double y, [double r = 4.6]) {
      circle(x, y, r, _dark);
      circle(x + r * 0.35, y - r * 0.35, r * 0.34, Colors.white);
    }

    void cheeks(double y, [double dx = 21]) {
      circle(50 - dx, y, 4.5, _blush);
      circle(50 + dx, y, 4.5, _blush);
    }

    switch (name) {
      case 'cat':
        const fur = Color(0xFFFFA94D);
        shape([22, 48, 25, 16, 48, 34], fur);
        shape([78, 48, 75, 16, 52, 34], fur);
        shape([28, 38, 30, 24, 40, 33], const Color(0xFFFFD0D9));
        shape([72, 38, 70, 24, 60, 33], const Color(0xFFFFD0D9));
        oval(50, 55, 62, 54, fur);
        for (final x in [43.0, 50.0, 57.0]) {
          line(x, 31, x, 38, const Color(0xFFD97B1E), 3);
        }
        oval(50, 65, 26, 18, const Color(0xFFFFF1E0));
        eye(38, 53);
        eye(62, 53);
        shape([46.5, 59, 53.5, 59, 50, 63], const Color(0xFFE8647C));
        smile(46, 63.5, 8);
        smile(54, 63.5, 8);
        for (final s in [-1.0, 1.0]) {
          line(50 + 19 * s, 62, 50 + 34 * s, 59, _dark, 1.4);
          line(50 + 19 * s, 66, 50 + 34 * s, 68, _dark, 1.4);
        }
      case 'panda':
        circle(27, 31, 12, _dark);
        circle(73, 31, 12, _dark);
        oval(50, 54, 64, 56, Colors.white);
        for (final s in [-1.0, 1.0]) {
          canvas
            ..save()
            ..translate(50 + 14 * s, 52)
            ..rotate(0.5 * s);
          canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 17, height: 21), Paint()..color = _dark);
          canvas.restore();
          circle(50 + 13 * s, 52, 4.6, Colors.white);
          circle(50 + 12.4 * s, 52.4, 3, _dark);
        }
        oval(50, 64, 9, 6, _dark);
        smile(50, 67, 12);
        cheeks(67, 23);
      case 'lion':
        for (var i = 0; i < 14; i++) {
          final a = i * math.pi / 7;
          circle(50 + 30 * math.cos(a), 53 + 30 * math.sin(a), 9.5, const Color(0xFFD9691E));
        }
        circle(50, 53, 30, const Color(0xFFD9691E));
        circle(29, 34, 7, const Color(0xFFFFC45C));
        circle(71, 34, 7, const Color(0xFFFFC45C));
        oval(50, 54, 50, 48, const Color(0xFFFFC45C));
        oval(50, 65, 24, 17, const Color(0xFFFFF1D6));
        eye(39, 51);
        eye(61, 51);
        oval(50, 59.5, 9, 6, const Color(0xFF8A3B12));
        smile(50, 63.5, 13);
        cheeks(61, 19);
      case 'bunny':
        for (final s in [-1.0, 1.0]) {
          canvas
            ..save()
            ..translate(50 + 13 * s, 28)
            ..rotate(0.14 * s);
          canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 17, height: 42), Paint()..color = Colors.white);
          canvas.drawOval(
              Rect.fromCenter(center: const Offset(0, 2), width: 8, height: 30), Paint()..color = const Color(0xFFFFB3CC));
          canvas.restore();
        }
        oval(50, 61, 58, 50, Colors.white);
        eye(39, 58);
        eye(61, 58);
        oval(50, 65, 7, 5, const Color(0xFFF27FB2));
        smile(46.5, 68, 7);
        smile(53.5, 68, 7);
        box(50, 74.5, 7, 6, 1.5, const Color(0xFFE6ECFA));
        line(50, 72, 50, 77, const Color(0xFFB9C4DE), 1);
        cheeks(67);
      case 'owl':
        const body = Color(0xFF8B5E3C);
        shape([22, 42, 24, 18, 46, 32], body);
        shape([78, 42, 76, 18, 54, 32], body);
        oval(50, 58, 62, 64, body);
        oval(50, 78, 38, 26, const Color(0xFFF0D6B5));
        circle(37, 49, 15, const Color(0xFFFFF4E0));
        circle(63, 49, 15, const Color(0xFFFFF4E0));
        eye(39, 49, 7);
        eye(61, 49, 7);
        shape([44.5, 57, 55.5, 57, 50, 67], const Color(0xFFFFB02E));
        for (final x in [42.0, 50.0, 58.0]) {
          smile(x, 74, 7, const Color(0xFFB98A5E));
        }
      case 'robot':
        line(50, 18, 50, 30, const Color(0xFF6B7A99), 3.5);
        circle(50, 17, 5.5, const Color(0xFFFF6F61));
        box(19, 55, 9, 20, 4, const Color(0xFF6B7A99));
        box(81, 55, 9, 20, 4, const Color(0xFF6B7A99));
        box(50, 55, 58, 50, 14, const Color(0xFF9DB2D9));
        box(50, 50, 46, 24, 11, const Color(0xFF243056));
        circle(39, 50, 6, const Color(0xFF6FF0E0));
        circle(61, 50, 6, const Color(0xFF6FF0E0));
        circle(40.8, 48.2, 1.9, Colors.white);
        circle(62.8, 48.2, 1.9, Colors.white);
        box(50, 71, 26, 8, 4, Colors.white);
        for (final x in [43.5, 50.0, 56.5]) {
          line(x, 68, x, 74, const Color(0xFF6B7A99), 1.4);
        }
    }
  }

  @override
  bool shouldRepaint(_CharacterPainter old) => old.name != name;
}
