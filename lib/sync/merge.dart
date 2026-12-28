/// Joins this device's data with the copy in Google Drive.
///
/// Every chapter, format, paper and set of games is an item with the time it
/// last changed. The newer version of each item wins, and a deleted item leaves
/// a marker so that another device doesn't bring it back. Stars are kept as one
/// count per device and added up, so playing on two devices loses nothing.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../games.dart';
import '../models.dart';

typedef Json = Map<String, dynamic>;

/// Fields that are empty don't count, so adding a new optional field to a model
/// later doesn't make every saved item look changed.
dynamic _canonical(dynamic v) {
  if (v is Map) {
    final keys = v.keys.map((k) => '$k').toList()..sort();
    return {
      for (final k in keys)
        if (!_isEmpty(v[k])) k: _canonical(v[k])
    };
  }
  if (v is List) return v.map(_canonical).toList();
  return v;
}

bool _isEmpty(dynamic v) => v == null || v == '' || (v is List && v.isEmpty) || (v is Map && v.isEmpty);

String hashOf(dynamic data) => md5.convert(utf8.encode(jsonEncode(_canonical(data)))).toString();

/// What this device last knew about one item.
class Stamp {
  String hash;

  /// The hash of the Drive version it came from, when that differs from [hash]
  /// (another app version may save extra fields).
  String source;
  int at;
  bool deleted;
  Stamp({required this.hash, required this.at, this.source = '', this.deleted = false});

  Json toJson() => {'h': hash, 'at': at, if (source.isNotEmpty) 's': source, if (deleted) 'del': true};

  factory Stamp.fromJson(Json j) =>
      Stamp(hash: toStr(j['h']), at: toInt(j['at']), source: toStr(j['s']), deleted: j['del'] == true);
}

/// Kept on the device next to the app data, one per signed-in account.
class SyncState {
  String email;
  String name;
  bool signedIn;

  /// The person chose "Continue without signing in".
  bool skipped;

  /// This device's data has been joined with [email]'s Drive at least once.
  bool joined;
  String deviceId;

  /// Changes not in Drive yet.
  bool dirty;
  int lastSync;

  /// Which saved data this describes (see AppStore.matchesSync).
  String session;
  Map<String, Stamp> stamps;

  /// Stars per device id, this device included.
  Map<String, Json> counters;

  SyncState({
    this.email = '',
    this.name = '',
    this.signedIn = false,
    this.skipped = false,
    this.joined = false,
    this.deviceId = '',
    this.dirty = false,
    this.lastSync = 0,
    this.session = '',
    Map<String, Stamp>? stamps,
    Map<String, Json>? counters,
  })  : stamps = stamps ?? {},
        counters = counters ?? {};

  Json toJson() => {
        'email': email,
        'name': name,
        'signedIn': signedIn,
        'skipped': skipped,
        'joined': joined,
        'deviceId': deviceId,
        'dirty': dirty,
        'lastSync': lastSync,
        'session': session,
        'stamps': stamps.map((k, v) => MapEntry(k, v.toJson())),
        'counters': counters,
      };

  factory SyncState.fromJson(Json j) => SyncState(
        email: toStr(j['email']),
        name: toStr(j['name']),
        signedIn: j['signedIn'] == true,
        skipped: j['skipped'] == true,
        joined: j['joined'] == true,
        deviceId: toStr(j['deviceId']),
        dirty: j['dirty'] == true,
        lastSync: toInt(j['lastSync']),
        session: toStr(j['session']),
        stamps: _maps(j['stamps']).map((k, v) => MapEntry(k, Stamp.fromJson(v))),
        counters: _maps(j['counters']),
      );

  /// Forgets what was synced, so the next sync joins from scratch.
  void forgetSync() {
    joined = false;
    dirty = false;
    lastSync = 0;
    deviceId = newId();
    stamps = {};
    counters = {};
  }
}

Map<String, Json> _maps(dynamic v) => {
      if (v is Map)
        for (final e in v.entries)
          if (e.value is Map) '${e.key}': Json.from(e.value as Map)
    };

/// The file in Drive.
class CloudDoc {
  static const formatVersion = 1;
  final int format;
  final Map<String, Json> items;
  final Map<String, Json> counters;
  CloudDoc({this.format = formatVersion, Map<String, Json>? items, Map<String, Json>? counters})
      : items = items ?? {},
        counters = counters ?? {};

  Json toJson() => {'app': 'srishti-papers', 'format': format, 'items': items, 'counters': counters};

  factory CloudDoc.fromJson(Json j) =>
      CloudDoc(format: toInt(j['format'], 1), items: _maps(j['items']), counters: _maps(j['counters']));

  /// Joins two copies of the file, for the rare case that two devices each
  /// made one at their first sign-in.
  static CloudDoc join(CloudDoc a, CloudDoc b) => CloudDoc(
        format: a.format > b.format ? a.format : b.format,
        items: _newest(a.items, b.items),
        counters: _newest(a.counters, b.counters),
      );
}

Map<String, Json> _newest(Map<String, Json> a, Map<String, Json> b) {
  final out = Map.of(a);
  b.forEach((k, v) {
    final mine = out[k];
    if (mine == null || toInt(v['at']) > toInt(mine['at'])) out[k] = v;
  });
  return out;
}

/// Compares the device's items with [state]'s stamps and records what changed
/// since the last look. An item seen for the first time ever keeps the time it
/// was made ([firstSeen]), so it can't beat a newer version already in Drive.
/// So do the child's details, which a second device may ask for before it has
/// seen the answers given on the first.
void stampChanges(SyncState state, Map<String, Json> local, int now, int Function(String key, Json data) firstSeen) {
  int later(int previous) => now > previous ? now : previous + 1;
  local.forEach((key, data) {
    final hash = hashOf(data);
    final s = state.stamps[key];
    if (s == null) {
      state.stamps[key] = Stamp(hash: hash, at: state.joined && key != 'profile' ? now : firstSeen(key, data));
      state.dirty = true;
    } else if (s.deleted || s.hash != hash) {
      state.stamps[key] = Stamp(hash: hash, at: later(s.at));
      state.dirty = true;
    }
  });
  state.stamps.forEach((key, s) {
    if (!s.deleted && !local.containsKey(key)) {
      state.stamps[key] = Stamp(hash: '', at: later(s.at), deleted: true);
      state.dirty = true;
    }
  });
}

/// The outcome of a merge: what to change on the device and what to upload.
class Merged {
  final CloudDoc doc;

  /// Items to put on the device; null means delete.
  final Map<String, Json?> toDevice;
  final PlayProgress progress;
  final bool uploadNeeded;
  Merged(this.doc, this.toDevice, this.progress, this.uploadNeeded);
}

const _counts = ['stars', 'gamesPlayed', 'perfectQuizzes'];

int _sum(Iterable<Json> counters, String field) => counters.fold(0, (a, c) => a + toInt(c[field]));

/// Call [stampChanges] first. Updates [state]'s stamps and counters.
Merged mergeWithCloud(SyncState state, Map<String, Json> local, PlayProgress progress, CloudDoc cloud, int now) {
  final items = <String, Json>{};
  final toDevice = <String, Json?>{};
  var upload = false;

  // Before the stamps change: the same chapter on both sides at the first join
  // means a backup file was copied across, stars included.
  final copied = !state.joined &&
      cloud.items.entries.any((e) => e.key.startsWith('chapter:') && e.value['del'] != true && local.containsKey(e.key));

  for (final key in {...cloud.items.keys, ...state.stamps.keys}) {
    final remote = cloud.items[key];
    final mine = state.stamps[key];
    if (remote == null || (mine != null && mine.at > toInt(remote['at']))) {
      items[key] = mine!.deleted ? {'at': mine.at, 'del': true} : {'at': mine.at, 'data': local[key]};
      upload = true;
      continue;
    }
    items[key] = remote;
    final at = toInt(remote['at']);
    if (remote['del'] == true) {
      if (mine != null && !mine.deleted) toDevice[key] = null;
      state.stamps[key] = Stamp(hash: '', at: at, deleted: true);
      continue;
    }
    final data = remote['data'];
    if (data is! Map) continue;
    final source = hashOf(data);
    if (mine != null && !mine.deleted && (mine.hash == source || mine.source == source)) {
      mine.at = at;
      continue;
    }
    toDevice[key] = Json.from(data);
    // The caller corrects the hash once the device has saved its own version.
    state.stamps[key] = Stamp(hash: source, at: at, source: source);
  }

  // Stars. This device's own count is its total minus the others it knew about.
  final id = state.deviceId;
  final known = Map.of(state.counters)..remove(id);
  final cloudOthers = Map.of(cloud.counters)..remove(id);
  final own = <String, dynamic>{};
  for (final f in _counts) {
    final total = toInt(progress.toJson()[f]);
    if (state.joined) {
      own[f] = total - _sum(known.values, f);
    } else if (copied) {
      final extra = total - _sum(cloudOthers.values, f);
      own[f] = extra > 0 ? extra : 0;
    } else {
      own[f] = total;
    }
  }
  own['days'] = List.of(progress.days);
  own['subjectsPlayed'] = List.of(progress.subjectsPlayed);
  final before = state.counters[id];
  final same = before != null && hashOf({...before}..remove('at')) == hashOf(own);
  own['at'] = same ? toInt(before['at']) : now;

  final counters = _newest(_newest(known, cloudOthers), {id: own});
  if (hashOf(counters) != hashOf(cloud.counters)) upload = true;
  state.counters = counters;

  Set<String> union(String f) => {for (final c in counters.values) ...strList(c[f])};
  final joined = PlayProgress(
    stars: _sum(counters.values, 'stars'),
    gamesPlayed: _sum(counters.values, 'gamesPlayed'),
    perfectQuizzes: _sum(counters.values, 'perfectQuizzes'),
    days: union('days').toList()..sort(),
    subjectsPlayed: {...progress.subjectsPlayed, ...union('subjectsPlayed')}.toList(),
  );
  return Merged(CloudDoc(items: items, counters: counters), toDevice, joined, upload);
}
