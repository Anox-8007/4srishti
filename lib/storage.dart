import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'games.dart';
import 'models.dart';

/// All app data, kept on the device only.
class AppStore extends ChangeNotifier {
  static const _key = 'srishti_data_v1';
  /// Flash-Lite: lighter and faster, and less often "busy" on the free tier.
  static const defaultModel = 'gemini-3.5-flash-lite';

  /// Earlier defaults. Someone still on one of these moves to the new
  /// default; a model typed in Settings by hand is kept.
  static const _oldDefaults = {'gemini-flash-latest'};

  String apiKey = '';
  String model = defaultModel;
  String gradeTag = 'Grade 4 – CBSE';
  List<String> subjects = List.of(defaultSubjects);

  List<Chapter> chapters = [];
  List<StyleTemplate> templates = [];
  List<Paper> papers = [];

  /// Games per chapter id, and the child's stars and streak.
  Map<String, GamePack> gamePacks = {};
  PlayProgress progress = PlayProgress();

  SharedPreferences? _prefs;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_key);
    if (raw != null && raw.isNotEmpty) {
      try {
        _fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (e) {
        debugPrint('Could not read saved data: $e');
      }
    }
  }

  void _fromJson(Map<String, dynamic> j) {
    apiKey = toStr(j['apiKey']);
    final savedModel = toStr(j['model']).trim();
    model = savedModel.isEmpty || _oldDefaults.contains(savedModel) ? defaultModel : savedModel;
    if (toStr(j['gradeTag']).isNotEmpty) gradeTag = toStr(j['gradeTag']);
    final subj = strList(j['subjects']);
    if (subj.isNotEmpty) subjects = subj;
    chapters = (j['chapters'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Chapter.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    templates = (j['templates'] as List? ?? [])
        .whereType<Map>()
        .map((e) => StyleTemplate.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    papers = (j['papers'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Paper.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    gamePacks = {
      for (final e in (j['gamePacks'] as List? ?? []).whereType<Map>())
        toStr(e['chapterId']): GamePack.fromJson(Map<String, dynamic>.from(e)),
    }..removeWhere((id, p) => id.isEmpty || !p.isPlayable);
    final prog = j['progress'];
    progress = prog is Map ? PlayProgress.fromJson(Map<String, dynamic>.from(prog)) : PlayProgress();
  }

  Map<String, dynamic> _toJson({bool includeKey = true}) => {
        'version': 1,
        if (includeKey) 'apiKey': apiKey,
        'model': model,
        'gradeTag': gradeTag,
        'subjects': subjects,
        'chapters': chapters.map((c) => c.toJson()).toList(),
        'templates': templates.map((t) => t.toJson()).toList(),
        'papers': papers.map((p) => p.toJson()).toList(),
        'gamePacks': gamePacks.values.map((g) => g.toJson()).toList(),
        'progress': progress.toJson(),
      };

  Future<void> save() async {
    notifyListeners();
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.setString(_key, jsonEncode(_toJson()));
  }

  /// Backup file contents. The API key is left out on purpose.
  String exportBackup() => const JsonEncoder.withIndent(' ').convert(_toJson(includeKey: false));

  Future<void> importBackup(String raw) async {
    final j = jsonDecode(raw);
    if (j is! Map<String, dynamic> || j['chapters'] == null) {
      throw const FormatException('This is not a Srishti Papers backup file.');
    }
    final keepKey = apiKey;
    _fromJson(j);
    if (apiKey.isEmpty) apiKey = keepKey;
    await save();
  }

  // ---------- Queries ----------

  List<Chapter> chaptersFor(String subject) => chapters
      .where((c) => c.subject == subject && c.gradeTag == gradeTag)
      .toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  List<StyleTemplate> templatesFor(String subject) =>
      templates.where((t) => t.subject == subject && t.gradeTag == gradeTag).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  List<Chapter> get currentChapters =>
      chapters.where((c) => c.gradeTag == gradeTag).toList();

  List<StyleTemplate> get currentTemplates =>
      templates.where((t) => t.gradeTag == gradeTag).toList();

  List<Paper> get sortedPapers => List.of(papers)..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  Chapter? chapterById(String id) {
    for (final c in chapters) {
      if (c.id == id) return c;
    }
    return null;
  }

  // ---------- Changes ----------

  /// Saves a chapter. Pages added to an existing chapter (same subject and
  /// name) are appended to it, so a long chapter can be uploaded in batches.
  Future<Chapter> saveChapter(Chapter draft) async {
    Chapter? existing;
    for (final c in chapters) {
      if (c.gradeTag == gradeTag &&
          c.subject == draft.subject &&
          c.name.trim().toLowerCase() == draft.name.trim().toLowerCase()) {
        existing = c;
        break;
      }
    }
    if (existing != null) {
      existing.text = '${existing.text}\n\n${draft.text}'.trim();
      existing.pages += draft.pages;
      existing.concepts = {...existing.concepts, ...draft.concepts}.toList();
      if (existing.topic.isEmpty) existing.topic = draft.topic;
      existing.updatedAt = DateTime.now();
      gamePacks.remove(existing.id); // new pages, so make fresh games next time
      await save();
      return existing;
    }
    draft.gradeTag = gradeTag;
    chapters.add(draft);
    await save();
    return draft;
  }

  Future<void> deleteChapter(Chapter c) async {
    chapters.removeWhere((e) => e.id == c.id);
    gamePacks.remove(c.id);
    await save();
  }

  Future<void> setChapterStatus(Chapter c, Status s) async {
    c.status = s;
    await save();
  }

  Future<void> saveTemplate(StyleTemplate t) async {
    t.gradeTag = gradeTag;
    templates.removeWhere((e) => e.id == t.id);
    templates.add(t);
    await save();
  }

  Future<void> deleteTemplate(StyleTemplate t) async {
    templates.removeWhere((e) => e.id == t.id);
    await save();
  }

  String nextPaperCode(String subject) {
    final letters = subject.replaceAll(RegExp(r'[^A-Za-z]'), '').toUpperCase();
    final prefix = letters.isEmpty ? 'PAP' : letters.substring(0, letters.length < 3 ? letters.length : 3);
    final n = papers.where((p) => p.subject == subject).length + 1;
    return '$prefix-${n.toString().padLeft(4, '0')}';
  }

  Future<void> addPaper(Paper p) async {
    papers.add(p);
    await save();
  }

  Future<void> deletePaper(Paper p) async {
    papers.removeWhere((e) => e.id == p.id);
    await save();
  }

  /// Tags a paper and passes the tag on to its chapters, which is what the
  /// "Weak areas" preset reads.
  Future<void> setPaperStatus(Paper p, Status s) async {
    p.status = s;
    for (final id in p.chapterIds) {
      final c = chapterById(id);
      if (c != null) c.status = s;
    }
    await save();
  }

  Future<void> saveGamePack(GamePack g) async {
    gamePacks[g.chapterId] = g;
    await save();
  }

  /// Adds a finished game's stars. A quiz with many wrong answers tags its
  /// chapter "Needs review", which feeds the "Weak areas only" paper preset.
  Future<void> recordGame({
    required Chapter chapter,
    required int stars,
    bool perfectQuiz = false,
    bool struggled = false,
  }) async {
    progress.record(stars: stars, subject: chapter.subject, when: DateTime.now(), perfectQuiz: perfectQuiz);
    if (struggled) chapter.status = Status.review;
    await save();
  }

  Future<void> updateSettings({String? apiKey, String? model, String? gradeTag, List<String>? subjects}) async {
    if (apiKey != null) this.apiKey = apiKey.trim();
    if (model != null) this.model = model.trim().isEmpty ? defaultModel : model.trim();
    if (gradeTag != null && gradeTag.trim().isNotEmpty) this.gradeTag = gradeTag.trim();
    if (subjects != null && subjects.isNotEmpty) this.subjects = subjects;
    await save();
  }
}

final store = AppStore();
