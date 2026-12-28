import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import '../private_files.dart';
import '../storage.dart';
import 'drive.dart';
import 'google_auth.dart';
import 'merge.dart';

enum SyncStatus {
  idle,
  syncing,

  /// No internet. The changes are safe on the device and go up later.
  offline,

  /// Google wants a tap before the app may use Drive again (web only, mostly).
  needsTap,
  error,
}

/// What to do with data on the device that belongs to another account.
enum OtherData { replace, add, cancel }

/// Signs in, and keeps the device and the family's Drive the same.
///
/// The device is always saved first, by [AppStore]. This class then sends the
/// changes to Drive a few seconds later and fetches what other devices changed.
class CloudSync extends ChangeNotifier with WidgetsBindingObserver {
  CloudSync(this._store, {DriveAuth? auth, DriveClient? drive, DateTime Function()? clock})
      : _auth = auth ?? GoogleDriveAuth(),
        _drive = drive ?? DriveClient(),
        _clock = clock ?? DateTime.now;

  static const _key = 'srishti_sync_v1';
  static const _deviceFile = 'device_id.txt';
  static const _afterChange = Duration(seconds: 4);
  static const _checkEvery = Duration(minutes: 2);

  final AppStore _store;
  final DriveAuth _auth;
  final DriveClient _drive;
  final DateTime Function() _clock;

  SyncState _state = SyncState();
  SyncStatus status = SyncStatus.idle;
  String message = '';
  String? _token;
  String _seenVersion = '';
  Timer? _soon;
  Timer? _regular;
  Future<void>? _running;
  bool _again = false;
  bool _applying = false;
  bool _started = false;

  bool get signedIn => _state.signedIn;
  bool get skipped => _state.skipped;

  /// Whether this device has changes that aren't in Drive.
  bool get hasUnsavedChanges {
    if (!signedIn) return false;
    if (_state.joined) _stamp();
    return _state.dirty || !_state.joined;
  }

  String get email => _state.email;
  String get name => _state.name;
  DateTime? get lastSync => _state.lastSync == 0 ? null : DateTime.fromMillisecondsSinceEpoch(_state.lastSync);

  int get _now => _clock().millisecondsSinceEpoch;

  // ---------- Start and stop ----------

  /// Call once, after the store has loaded.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final raw = prefs.getString(_key);
      if (raw != null) _state = SyncState.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
    } catch (e) {
      debugPrint('Could not read the sync state: $e');
    }
    // Without this, data that went missing here would look deleted by the
    // person, and the copy in Drive would go too.
    final lost = _state.joined && !_store.matchesSync(_state.session);
    if (lost) _state.forgetSync();
    _store.syncSession = _state.session;
    // On Android the id isn't in phone backups, so a new phone set up from a
    // backup counts as a new device and its stars aren't mixed up.
    final saved = await readPrivate(_deviceFile);
    if (!lost && saved != null && saved.isNotEmpty) {
      _state.deviceId = saved;
    } else {
      final id = newId();
      if (await writePrivate(_deviceFile, id) || _state.deviceId.isEmpty) _state.deviceId = id;
    }
    _started = true;
    _store.addListener(_onStoreChanged);
    WidgetsBinding.instance.addObserver(this);
    // Ready before the first tap: a browser only allows the window right after one.
    unawaited(_auth.init().catchError((Object e) => debugPrint('Google sign-in not ready: $e')));
    if (signedIn) {
      _startRegular();
      unawaited(sync());
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _soon?.cancel();
    _regular?.cancel();
    if (_started) {
      _store.removeListener(_onStoreChanged);
      WidgetsBinding.instance.removeObserver(this);
    }
    super.dispose();
  }

  void _startRegular() {
    _regular?.cancel();
    _regular = Timer.periodic(_checkEvery, (_) => sync());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!signedIn) return;
    if (state == AppLifecycleState.resumed) {
      _startRegular();
      sync();
    } else if (state == AppLifecycleState.paused) {
      _regular?.cancel();
      if (_soon?.isActive ?? false) sync(); // don't wait for the timer
    }
  }

  void _onStoreChanged() {
    if (!signedIn || _applying) return;
    _soon?.cancel();
    _soon = Timer(_afterChange, sync);
  }

  Future<void> _saveState() async {
    // Stamps must never be ahead of the data on the device (see load).
    if (_store.saveFailed) _state.forgetSync();
    _state.session = _store.syncSession = _store.savedSession;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(_state.toJson()));
  }

  void _show(SyncStatus s, [String text = '']) {
    status = s;
    message = text;
    notifyListeners();
  }

  // ---------- Account ----------

  Future<void> skip() async {
    _state.skipped = true;
    await _saveState();
    notifyListeners();
  }

  /// Signs in and does the first sync. [onOtherData] is asked when the device
  /// still holds data that was synced with a different account. False when the
  /// person cancelled.
  Future<bool> signIn(Future<OtherData> Function(String otherEmail) onOtherData) async {
    final ({String token, String email, String name}) who;
    try {
      who = await _auth.signIn();
    } on SignInCancelled {
      return false;
    }
    var (:token, :email, :name) = who;
    if (email.isEmpty) (:email, :name) = await _drive.account(token);
    if (email.isEmpty) throw SignInException('Google didn\'t say which account this is. Please try again.');

    if (_state.joined && _state.email != email) {
      if (_store.hasData) {
        switch (await onOtherData(_state.email)) {
          case OtherData.cancel:
            await _signOutQuietly();
            return false;
          case OtherData.replace:
            await _store.clearAll(keepKey: true);
          case OtherData.add:
            break;
        }
      } else {
        await _store.clearAll(keepKey: true); // the other child's name and settings
      }
      _state.forgetSync();
      await writePrivate(_deviceFile, _state.deviceId);
    }
    _token = token;
    _seenVersion = '';
    _state
      ..email = email
      ..name = name
      ..signedIn = true
      ..skipped = false;
    await _saveState();
    _startRegular();
    await sync();
    notifyListeners();
    return true;
  }

  /// Lets the app use Drive again after Google asked for a tap.
  Future<void> reconnect() async {
    final token = await _auth.askToken(email);
    final who = await _drive.account(token);
    if (who.email.isNotEmpty && who.email != email) {
      await _auth.dropToken(token);
      throw SignInException('That was ${who.email}, but this device uses $email. Sign out first to change the account.');
    }
    _token = token;
    await sync();
  }

  /// Sends the last changes, then signs out. [removeData] also clears this
  /// device, for a shared computer. The copy in Drive stays.
  Future<void> signOut({required bool removeData}) async {
    _soon?.cancel();
    _regular?.cancel();
    await sync();
    _state.signedIn = false;
    if (removeData) {
      // The sync state goes last: if this stops halfway, nothing is signed in.
      await _saveState();
      await _store.clearAll();
      _state = SyncState()..forgetSync();
      await writePrivate(_deviceFile, _state.deviceId);
    }
    await _saveState();
    _token = null;
    _seenVersion = '';
    await _signOutQuietly();
    _show(SyncStatus.idle);
  }

  Future<void> _signOutQuietly() async {
    try {
      await _auth.signOut();
    } catch (e) {
      debugPrint('Google sign-out: $e');
    }
  }

  // ---------- Sync ----------

  /// Syncs now. Calls that arrive while one is running share one more run.
  Future<void> sync() {
    if (!signedIn) return Future.value();
    if (_running != null) {
      _again = true;
      return _running!;
    }
    _soon?.cancel();
    return _running = _loop().whenComplete(() => _running = null);
  }

  Future<void> _loop() async {
    do {
      _again = false;
      await _syncAndReport();
    } while (_again && signedIn && status == SyncStatus.idle);
  }

  Future<void> _syncAndReport() async {
    try {
      _token ??= await _auth.quietToken(email);
      if (_token == null) return _show(SyncStatus.needsTap);
      _show(SyncStatus.syncing);
      try {
        await _syncOnce(_token!);
      } on DriveAuthException {
        // The token ran out. Try once with a fresh one.
        await _auth.dropToken(_token!);
        _token = await _auth.quietToken(email);
        if (_token == null) return _show(SyncStatus.needsTap);
        await _syncOnce(_token!);
      }
      _show(SyncStatus.idle);
    } on DriveAuthException {
      _token = null;
      _show(SyncStatus.needsTap);
    } on DriveMissingException {
      _show(SyncStatus.error, 'Google Drive is still catching up. It will be tried again.');
    } on DriveException catch (e) {
      _show(SyncStatus.error, e.message);
    } on StoreFullException {
      _show(SyncStatus.error, 'This browser has no room left for the app\'s data, so it can\'t sync here.');
    } on http.ClientException {
      _show(SyncStatus.offline);
    } on TimeoutException {
      _show(SyncStatus.offline);
    } catch (e, st) {
      if ('$e'.contains('SocketException') || '$e'.contains('HandshakeException')) return _show(SyncStatus.offline);
      debugPrint('Sync failed: $e\n$st');
      _show(SyncStatus.error, 'Syncing didn\'t work. It will be tried again.');
    }
  }

  Future<void> _syncOnce(String token) async {
    if (_store.saveFailed) await _store.save(); // throws if there's still no room
    final files = await _drive.find(token);
    _stamp();
    if (files.length == 1 && files.single.version == _seenVersion && !_state.dirty) {
      return _finish(files.single.version);
    }

    var cloud = CloudDoc();
    for (final f in files) {
      cloud = CloudDoc.join(cloud, await _drive.download(token, f.id));
    }

    // No waiting between here and the store's own change, so an edit made
    // during the download is included.
    _stamp();
    final local = _store.syncItems();
    final merged = mergeWithCloud(_state, local, _store.progress, cloud, _now);
    if (merged.toDevice.isNotEmpty || hashOf(merged.progress.toJson()) != hashOf(_store.progress.toJson())) {
      _applying = true;
      try {
        await _store.applySync(merged.toDevice, merged.progress, afterChange: () => _matchStamps(merged.toDevice));
      } finally {
        _applying = false;
      }
    }
    _state.joined = true;
    // Only now: if the app stopped before this, the next sync works it out again.
    await _saveState();

    var version = files.length == 1 ? files.single.version : '';
    if (merged.uploadNeeded || files.length != 1) {
      final saved = files.isEmpty
          ? await _drive.create(token, merged.doc)
          : await _drive.update(token, files.first.id, merged.doc);
      version = saved.version;
      for (final extra in files.skip(1)) {
        await _drive.delete(token, extra.id);
      }
    }
    // Edits made during the upload are found by the next look.
    _state.dirty = false;
    return _finish(version);
  }

  Future<void> _finish(String version) async {
    _seenVersion = version;
    _state.lastSync = _now;
    await _saveState();
  }

  void _stamp() {
    stampChanges(_state, _store.syncItems(), _now, _store.firstSeen);
    final own = _state.counters[_state.deviceId];
    if (own == null || _countersChanged()) _state.dirty = true;
  }

  bool _countersChanged() {
    var stars = 0, games = 0;
    for (final c in _state.counters.values) {
      stars += toInt(c['stars']);
      games += toInt(c['gamesPlayed']);
    }
    return stars != _store.progress.stars || games != _store.progress.gamesPlayed;
  }

  /// Stamps describe the items as this version of the app saves them, so a file
  /// written by another version isn't mistaken for an edit made here.
  void _matchStamps(Map<String, Json?> changed) {
    final local = _store.syncItems();
    for (final e in changed.entries) {
      if (e.value == null) continue;
      final mine = local[e.key];
      if (mine == null) {
        _state.stamps.remove(e.key); // not something this version can keep
      } else {
        _state.stamps[e.key]!.hash = hashOf(mine);
      }
    }
  }
}

final cloud = CloudSync(store);
