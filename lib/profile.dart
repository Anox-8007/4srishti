/// Who the app is for: the child's name, avatar and what goes on papers.
library;

import 'package:characters/characters.dart';

import 'models.dart';

/// Ready-made avatars, drawn in lib/avatar.dart. The names are saved, so keep them.
const avatarCharacters = <String>['cat', 'panda', 'lion', 'bunny', 'owl', 'robot'];

/// Saved in [ChildProfile.avatar] when the avatar is the first letter of the name.
const letterAvatar = 'letter';

const maxNameLength = 30;

class ChildProfile {
  final String name;

  /// [letterAvatar] or one of [avatarCharacters].
  final String avatar;

  /// Which of the avatar colours (lib/avatar.dart) the letter uses.
  final int colour;
  final String school;

  /// The section within the class, such as "B".
  final String section;

  /// The first-time questions were answered or skipped, so don't ask again.
  final bool setupDone;

  const ChildProfile({
    this.name = '',
    this.avatar = letterAvatar,
    this.colour = 0,
    this.school = '',
    this.section = '',
    this.setupDone = false,
  });

  /// "S" for Sam, or empty without a name. Works for Hindi and Malayalam too.
  String get letter => name.isEmpty ? '' : name.characters.first.toUpperCase();

  String get greeting => name.isEmpty ? 'Hi there!' : 'Hi, $name!';

  /// [text] said to the child: "Great job, Sam!", or "Great job!" without a name.
  String cheer(String text) => name.isEmpty ? '$text!' : '$text, $name!';

  ChildProfile copyWith({String? name, String? avatar, int? colour, String? school, String? section, bool? setupDone}) =>
      ChildProfile(
        name: name?.trim() ?? this.name,
        avatar: avatar ?? this.avatar,
        colour: colour ?? this.colour,
        school: school?.trim() ?? this.school,
        section: section?.trim() ?? this.section,
        setupDone: setupDone ?? this.setupDone,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'avatar': avatar,
        'colour': colour,
        'school': school,
        'section': section,
        'setupDone': setupDone,
      };

  factory ChildProfile.fromJson(Map<String, dynamic> j) => ChildProfile(
        name: toStr(j['name']).trim(),
        avatar: avatarCharacters.contains(j['avatar']) ? toStr(j['avatar']) : letterAvatar,
        colour: toInt(j['colour']),
        school: toStr(j['school']).trim(),
        section: toStr(j['section']).trim(),
        setupDone: j['setupDone'] == true,
      );
}

/// Splits "Grade 4 – CBSE" into its grade and board. The board is empty when
/// the text has no dash.
({String grade, String board}) splitGradeTag(String tag) {
  final m = RegExp(r'^(.+?)\s*[–—-]\s*(.+)$').firstMatch(tag.trim());
  return m == null ? (grade: tag.trim(), board: '') : (grade: m[1]!, board: m[2]!);
}

String joinGradeTag(String grade, String board) => board.isEmpty ? grade : '$grade – $board';

/// What is printed about the child at the top of a question paper. Empty parts
/// are left out.
class PaperHeading {
  final String school;
  final String name;
  final String className;
  const PaperHeading({this.school = '', this.name = '', this.className = ''});

  static const none = PaperHeading();

  /// The class comes from the paper's own school year, so last year's papers
  /// keep last year's class. The section is only known for the current year.
  factory PaperHeading.of(ChildProfile child, Paper paper, String currentGradeTag) {
    // Nothing was filled in, so the paper stays as it always was.
    if (child.name.isEmpty && child.school.isEmpty && child.section.isEmpty) return none;
    final grade = splitGradeTag(paper.gradeTag).grade.replaceFirst(RegExp(r'^(grade|class)\s+', caseSensitive: false), '');
    final section = paper.gradeTag == currentGradeTag ? child.section : '';
    return PaperHeading(
      school: child.school,
      name: child.name,
      className: [grade, section].where((s) => s.isNotEmpty).join(' '),
    );
  }
}
