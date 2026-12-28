import 'dart:async';

import 'package:flutter/material.dart';

import '../avatar.dart';
import '../models.dart';
import '../profile.dart';
import '../storage.dart';
import '../sync/cloud_sync.dart';
import '../theme.dart';
import '../widgets.dart';
import 'account_section.dart';

/// Asks about the child once, then shows the app. A device that is signed in
/// gets the answers from the family's Drive instead of asking again.
class SetupGate extends StatefulWidget {
  const SetupGate({super.key, required this.child});
  final Widget child;

  @override
  State<SetupGate> createState() => _SetupGateState();
}

class _SetupGateState extends State<SetupGate> {
  /// While Drive is being read at the start, the answers may still arrive. Not
  /// for long, though: a slow connection mustn't hold the app back.
  static const _patience = Duration(seconds: 6);
  bool _waiting = !store.profile.setupDone && cloud.signedIn && cloud.status == SyncStatus.syncing;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (!_waiting) return;
    _timer = Timer(_patience, _stopWaiting);
    cloud.addListener(_onCloud);
  }

  void _onCloud() {
    if (cloud.status != SyncStatus.syncing) _stopWaiting();
  }

  void _stopWaiting() {
    _timer?.cancel();
    cloud.removeListener(_onCloud);
    if (mounted && _waiting) setState(() => _waiting = false);
  }

  @override
  void dispose() {
    _timer?.cancel();
    cloud.removeListener(_onCloud);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => store.profile.setupDone
            ? widget.child
            : _waiting
                ? const Scaffold(body: Center(child: CircularProgressIndicator()))
                : const SetupScreen(),
      );
}

const _grades = <String>[
  'LKG', 'UKG', 'Grade 1', 'Grade 2', 'Grade 3', 'Grade 4', 'Grade 5', 'Grade 6', //
  'Grade 7', 'Grade 8', 'Grade 9', 'Grade 10', 'Grade 11', 'Grade 12',
];
const _boards = <String>['CBSE', 'ICSE', 'State board', 'Cambridge', 'IB'];
const _moreSubjects = <String>['EVS', 'Computer', 'Arabic', 'Sanskrit', 'Tamil', 'French'];

/// The first-time questions: name and avatar, grade and board, subjects.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  /// Someone who used the app before this was added keeps their choices.
  final bool _returning = store.isCustomised;

  int _step = 0;
  ChildProfile _child = store.profile;
  late final _name = TextEditingController(text: _child.name);
  late final _school = TextEditingController(text: _child.school);
  late final _section = TextEditingController(text: _child.section);
  final _otherBoard = TextEditingController();
  final _newSubject = TextEditingController();
  final _scroll = ScrollController();

  late final _before = _returning ? splitGradeTag(store.gradeTag) : (grade: '', board: '');
  late String _grade = _before.grade;
  late String _board = _before.board;
  bool _boardIsOther = false;

  late final List<String> _choices = {
    if (_returning) ...store.subjects,
    ...defaultSubjects,
    ..._moreSubjects,
  }.toList();
  late final Set<String> _picked = {if (_returning) ...store.subjects};
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _school, _section, _otherBoard, _newSubject]) {
      c.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  String get _chosenBoard => _boardIsOther ? _otherBoard.text.trim() : _board;

  /// Chapters are filed under this exact text, so an unchanged choice keeps the
  /// saved spelling.
  String get _gradeTag => _returning && _grade == _before.grade && _chosenBoard == _before.board
      ? store.gradeTag
      : joinGradeTag(_grade, _chosenBoard);

  bool get _canGoOn => switch (_step) {
        0 => _name.text.trim().isNotEmpty,
        // A returning family may have typed a year without a board.
        1 => _grade.isNotEmpty && (_chosenBoard.isNotEmpty || (_returning && _gradeTag == store.gradeTag)),
        _ => _picked.isNotEmpty,
      };

  void _go(int step) {
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _save(Future<void> Function() save) async {
    setState(() => _saving = true);
    try {
      await save();
    } catch (e) {
      if (mounted) showMessage(context, 'Couldn\'t save: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _finish() => _save(() => store.updateSettings(
        gradeTag: _gradeTag,
        subjects: _choices.where(_picked.contains).toList(),
        profile: _child.copyWith(
            name: _name.text, school: _school.text, section: _section.text, setupDone: true),
      ));

  Future<void> _skip() => _save(() => store.updateSettings(profile: store.profile.copyWith(setupDone: true)));

  void _addSubject() {
    final s = _newSubject.text.trim();
    if (s.isEmpty) return;
    final known = _choices.where((c) => c.toLowerCase() == s.toLowerCase()).firstOrNull;
    setState(() {
      if (known == null) _choices.add(s);
      _picked.add(known ?? s);
      _newSubject.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final (title, subtitle, page) = switch (_step) {
      0 => ('Who is learning?', 'The app will say hello by name.', _namePage()),
      1 => ('Which class?', 'Chapters and papers are kept by class.', _gradePage()),
      _ => ('Which subjects?', 'You can add more later in Settings.', _subjectPage()),
    };
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _go(_step - 1);
      },
      child: Scaffold(
        body: Column(children: [
          Expanded(
            child: ListView(controller: _scroll, padding: EdgeInsets.zero, children: [
              ColourHeader(
                title: title,
                subtitle: 'Step ${_step + 1} of 3 · $subtitle',
                leading: _step == 0
                    ? null
                    : HeaderIconButton(icon: Icons.arrow_back_rounded, tooltip: 'Back', onPressed: () => _go(_step - 1)),
              ),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Padding(padding: const EdgeInsets.all(16), child: page),
                ),
              ),
            ]),
          ),
          SafeArea(
            top: false,
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    BigButton(
                      label: _step < 2 ? 'Next' : 'Start',
                      onPressed: _saving || !_canGoOn ? null : (_step < 2 ? () => _go(_step + 1) : _finish),
                    ),
                    if (_step == 0) ...[
                      const SizedBox(height: 6),
                      TextButton(onPressed: _saving ? null : _skip, child: const Text('Skip for now')),
                    ],
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _namePage() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Set up on another device already? Then connecting brings it here.
        const ReconnectBanner(),
        const SizedBox(height: 8),
        Center(child: ChildAvatar(_child.copyWith(name: _name.text), size: 104)),
        const SizedBox(height: 18),
        TextField(
          controller: _name,
          maxLength: maxNameLength,
          textCapitalization: TextCapitalization.words,
          autocorrect: false,
          decoration: const InputDecoration(labelText: 'Child\'s first name'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        Text('Pick a picture', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        AvatarPicker(child: _child.copyWith(name: _name.text), onChanged: (c) => setState(() => _child = c)),
      ]);

  Widget _chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        selectedColor: AppColors.blue,
        labelStyle:
            TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w800, color: selected ? Colors.white : AppColors.blue),
        onSelected: (_) => onTap(),
      );

  Widget _gradePage() {
    final theme = Theme.of(context).textTheme;
    final moved = _returning && store.hasData && _grade.isNotEmpty && _gradeTag != store.gradeTag;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Grade', style: theme.titleMedium),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (final g in {if (_before.grade.isNotEmpty && !_grades.contains(_before.grade)) _before.grade, ..._grades})
          _chip(g, _grade == g, () => setState(() => _grade = g)),
      ]),
      const SizedBox(height: 18),
      Text('Board', style: theme.titleMedium),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (final b in {if (_before.board.isNotEmpty && !_boards.contains(_before.board)) _before.board, ..._boards})
          _chip(b, !_boardIsOther && _board == b, () => setState(() {
                _board = b;
                _boardIsOther = false;
              })),
        _chip('Other', _boardIsOther, () => setState(() => _boardIsOther = true)),
      ]),
      if (_boardIsOther) ...[
        const SizedBox(height: 10),
        TextField(
          controller: _otherBoard,
          maxLength: 30,
          decoration: const InputDecoration(labelText: 'Name of the board'),
          onChanged: (_) => setState(() {}),
        ),
      ],
      if (moved) ...[
        const SizedBox(height: 14),
        SoftCard(
          color: AppColors.yellowSoft,
          child: Text(
              'Your saved chapters are under "${store.gradeTag}". They stay saved, and you see them again when you switch back in Settings.',
              style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF7A4700))),
        ),
      ],
      const SizedBox(height: 22),
      Text('For the top of each paper', style: theme.titleMedium),
      const SizedBox(height: 2),
      const Text('Both are optional. Anything left blank isn\'t printed.',
          style: TextStyle(color: AppColors.muted, fontSize: 13, fontWeight: FontWeight.w600)),
      const SizedBox(height: 10),
      PaperDetailsFields(school: _school, section: _section),
    ]);
  }

  Widget _subjectPage() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final s in _choices)
            _chip(s, _picked.contains(s), () => setState(() => _picked.contains(s) ? _picked.remove(s) : _picked.add(s))),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _newSubject,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Add another subject'),
              onSubmitted: (_) => _addSubject(),
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton(onPressed: _addSubject, child: const Text('Add')),
        ]),
        if (_picked.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 16),
            child: Text('Pick at least one subject.',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700)),
          ),
      ]);
}

/// School and section, printed with the name at the top of each paper.
class PaperDetailsFields extends StatelessWidget {
  final TextEditingController school;
  final TextEditingController section;
  const PaperDetailsFields({super.key, required this.school, required this.section});

  @override
  Widget build(BuildContext context) => Column(children: [
        TextField(
          controller: school,
          maxLength: 80,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'School', counterText: ''),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: section,
          maxLength: 10,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(labelText: 'Section, such as B', counterText: ''),
        ),
      ]);
}
