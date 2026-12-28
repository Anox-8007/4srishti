import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'games.dart';
import 'models.dart';
import 'private_files.dart';
import 'profile.dart';

/// The browser's storage for this site is full.
class StoreFullException implements Exception {
  @override
  String toString() => 'There is no room left to save on this device.';
}

/// All app data, saved on the device first. When someone is signed in,
/// lib/sync/cloud_sync.dart keeps a copy in their Google Drive.
class AppStore extends ChangeNotifier {
  static const _key = 'srishti_data_v1';
  static const defaultModel = 'gemini-flash-latest';

  String apiKey = '';
  String model = defaultModel;
  static const defaultGradeTag = 'Grade 4 – CBSE';
  String gradeTag = defaultGradeTag;
  List<String> subjects = List.of(defaultSubjects);

  /// The child the app is for.
  ChildProfile profile = const ChildProfile();

  List<Chapter> chapters = [];
  List<StyleTemplate> templates = [];
  List<Paper> papers = [];

  /// Games per chapter id, and the child's stars and streak.
  Map<String, GamePack> gamePacks = {};
  PlayProgress progress = PlayProgress();

  static const _keyFile = 'gemini_key.txt';

  SharedPreferences? _prefs;
  String? _savedKey; // what the private file holds, null until known

  /// This run of the app. Saved with the data so that [matchesSync] works.
  final String session = newId();

  /// The run that saved the data now on the device.
  String savedSession = '';

  /// The [savedSession] that the sync state describes, set by CloudSync.
  String syncSession = '';
  String _loadedSession = '';
  String _loadedBase = '';
  bool _loaded = false;

  /// The last save didn't reach the device, so memory is ahead of it.
  bool saveFailed = false;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_key);
    if (raw != null && raw.isNotEmpty) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        _fromJson(j);
        savedSession = _loadedSession = toStr(j['session']);
        _loadedBase = toStr(j['syncSession']);
        _loaded = true;
      } catch (e) {
        debugPrint('Could not read saved data: $e');
      }
    }
    // Up to build 9 the Gemini key was saved with the rest of the data, which
    // Android copies to the phone's backup. Move it out.
    final key = await readPrivate(_keyFile);
    if (apiKey.isEmpty) {
      _savedKey = key;
      apiKey = key ?? '';
    } else if (_loaded && await _keepKeyPrivate()) {
      await save();
    }
  }

  /// True once the Gemini key is in its own file, outside phone backups.
  Future<bool> _keepKeyPrivate() async {
    if ((_savedKey ?? '') == apiKey) return true;
    if (!await writePrivate(_keyFile, apiKey)) return false;
    _savedKey = apiKey;
    return true;
  }

  /// Whether the loaded data is what a sync state made for [savedSession]
  /// [run] describes, plus later edits. It isn't if the data was lost or damaged, or
  /// if an older browser tab saved over it. Build 9 and earlier save no run.
  bool matchesSync(String run) =>
      _loaded && (_loadedSession.isEmpty || _loadedSession == run || _loadedBase == run);

  void _fromJson(Map<String, dynamic> j) {
    apiKey = toStr(j['apiKey']);
    model = toStr(j['model']).isEmpty ? defaultModel : toStr(j['model']);
    if (toStr(j['gradeTag']).isNotEmpty) gradeTag = toStr(j['gradeTag']);
    final subj = strList(j['subjects']);
    if (subj.isNotEmpty) subjects = subj;
    // A backup from before this was added keeps the details already here.
    final child = j['profile'];
    if (child is Map) profile = ChildProfile.fromJson(Map<String, dynamic>.from(child));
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

  Map<String, dynamic> _toJson({bool includeKey = false, bool forDevice = false}) => {
        'version': 1,
        if (forDevice) 'session': session,
        if (forDevice) 'syncSession': syncSession,
        if (includeKey) 'apiKey': apiKey,
        'model': model,
        'gradeTag': gradeTag,
        'subjects': subjects,
        if (profile.setupDone) 'profile': profile.toJson(),
        'chapters': chapters.map((c) => c.toJson()).toList(),
        'templates': templates.map((t) => t.toJson()).toList(),
        'papers': papers.map((p) => p.toJson()).toList(),
        'gamePacks': gamePacks.values.map((g) => g.toJson()).toList(),
        'progress': progress.toJson(),
      };

  Future<void> save() async {
    notifyListeners();
    final keyIsPrivate = await _keepKeyPrivate();
    _prefs ??= await SharedPreferences.getInstance();
    try {
      final ok = await _prefs!.setString(_key, jsonEncode(_toJson(includeKey: !keyIsPrivate, forDevice: true)));
      if (!ok) throw StoreFullException();
      saveFailed = false;
      savedSession = session;
    } catch (e) {
      saveFailed = true;
      if ('$e'.contains('Quota')) throw StoreFullException();
      rethrow;
    }
  }

  /// Backup file contents. The API key is left out on purpose.
  String exportBackup() => const JsonEncoder.withIndent(' ').convert(_toJson());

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

  // ---------- Sync ----------

  bool get hasData => chapters.isNotEmpty || templates.isNotEmpty || papers.isNotEmpty || progress.gamesPlayed > 0;

  /// Someone has used the app before, so its settings are their own choices.
  bool get isCustomised =>
      hasData || apiKey.isNotEmpty || gradeTag != defaultGradeTag || !listEquals(subjects, defaultSubjects);

  /// Everything that syncs, one entry per item. The Gemini key is left out on
  /// purpose, and stars are handled apart (see mergeWithCloud).
  Map<String, Map<String, dynamic>> syncItems() => {
        'settings': {'model': model, 'gradeTag': gradeTag, 'subjects': subjects},
        // Apart from the settings, because build 11 and earlier would drop it there.
        if (profile.setupDone) 'profile': profile.toJson(),
        for (final c in chapters) 'chapter:${c.id}': c.toJson(),
        for (final t in templates) 'template:${t.id}': t.toJson(),
        for (final p in papers) 'paper:${p.id}': p.toJson(),
        for (final g in gamePacks.values) 'games:${g.chapterId}': g.toJson(),
      };

  /// When an item last changed, as far as it says itself. Settings and the
  /// child's details count as oldest, so a new device takes over the family's.
  int firstSeen(String key, Map<String, dynamic> data) => key == 'settings' || key == 'profile'
      ? 0
      : toDate(data['updatedAt'] ?? data['createdAt']).millisecondsSinceEpoch;

  /// Puts changes from Drive on this device; a null item is deleted. Items that
  /// didn't change keep their objects, because open screens hold on to them.
  Future<void> applySync(
    Map<String, Map<String, dynamic>?> changes,
    PlayProgress joined, {
    required VoidCallback afterChange,
  }) async {
    for (final e in changes.entries) {
      final cut = e.key.indexOf(':');
      final kind = cut < 0 ? e.key : e.key.substring(0, cut);
      final id = e.key.substring(cut + 1);
      final data = e.value;
      switch (kind) {
        case 'settings' when data != null:
          if (toStr(data['model']).isNotEmpty) model = toStr(data['model']);
          if (toStr(data['gradeTag']).isNotEmpty) gradeTag = toStr(data['gradeTag']);
          final subj = strList(data['subjects']);
          if (subj.isNotEmpty) subjects = subj;
        case 'profile' when data != null:
          profile = ChildProfile.fromJson(data);
        case 'chapter':
          _put(chapters, (c) => c.id == id, data == null ? null : Chapter.fromJson(data));
        case 'template':
          _put(templates, (t) => t.id == id, data == null ? null : StyleTemplate.fromJson(data));
        case 'paper':
          _put(papers, (p) => p.id == id, data == null ? null : Paper.fromJson(data));
        case 'games':
          final pack = data == null ? null : GamePack.fromJson(data);
          pack == null || !pack.isPlayable ? gamePacks.remove(id) : gamePacks[id] = pack;
      }
    }
    progress = joined;
    afterChange();
    await save();
  }

  static void _put<T>(List<T> list, bool Function(T) same, T? value) {
    final i = list.indexWhere(same);
    if (value == null) {
      if (i >= 0) list.removeAt(i);
    } else if (i >= 0) {
      list[i] = value;
    } else {
      list.add(value);
    }
  }

  /// Empties the app on this device.
  Future<void> clearAll({bool keepKey = false}) async {
    if (!keepKey) apiKey = '';
    model = defaultModel;
    gradeTag = defaultGradeTag;
    subjects = List.of(defaultSubjects);
    profile = const ChildProfile();
    chapters = [];
    templates = [];
    papers = [];
    gamePacks = {};
    progress = PlayProgress();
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
    chapterById(c.id)?.status = s; // a sync may have replaced the open one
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
    for (final e in papers) {
      if (e.id == p.id) e.status = s; // a sync may have replaced the open one
    }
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

  Future<void> updateSettings({
    String? apiKey,
    String? model,
    String? gradeTag,
    List<String>? subjects,
    ChildProfile? profile,
  }) async {
    if (apiKey != null) this.apiKey = apiKey.trim();
    if (model != null) this.model = model.trim().isEmpty ? defaultModel : model.trim();
    if (gradeTag != null && gradeTag.trim().isNotEmpty) this.gradeTag = gradeTag.trim();
    if (subjects != null && subjects.isNotEmpty) this.subjects = subjects;
    if (profile != null) this.profile = profile;
    await save();
  }
}

final store = AppStore();
