import 'package:flutter/foundation.dart';

import '../domain/auto_backup.dart';
import '../domain/backup_contents.dart';
import '../domain/stores.dart';

/// An automatic backup that only looks like one. It starts off, and everything
/// it shows can be set.
// policy: allow-public-api one of the sample stores.
class SampleAutoBackup extends ChangeNotifier implements AutoBackupStore {
  SampleAutoBackup(this.now, {required this.openBackup});
  final Clock now;

  /// Opens an earlier day.
  final Future<({BackupResult result, OpenBackup? backup})> Function()
  openBackup;

  /// What a person did, in this order.
  final calls = <String>[];

  /// What the app said about itself.
  final moments = <String>[];

  /// What the next set-up finds on the server, or why it fails.
  ServerAnswer answered = const ServerReached([]);
  AutoBackupIssue? setUpIssue;
  JoinPreview preview = const JoinPreview(contents: BackupContents());

  /// What the last steps come to, one after the other, and then `done`.
  final ends = <JoinEnd>[];
  JoinEnd previewEnd = JoinEnd.done;
  MuchDeleted? joinQuestion;
  GoBackEnd wentBack = GoBackEnd.done;

  /// Null cannot be reached.
  List<SavedDay>? saved = [];
  final _quiet = <ValueGetter<bool>>[];

  // policy: allow-public-api a test asks what the app would ask.
  bool get isQuiet => _quiet.any((isQuiet) => isQuiet());

  void change(VoidCallback change) {
    change();
    notifyListeners();
  }

  /// On, as after a set-up.
  void turnOn() => change(() {
    state = AutoBackupState.on;
    server = 'cloud.example';
    savedAt = now();
    issue = null;
    remembers = false;
    phones = [
      (name: 'iPhone', savedAt: savedAt, isThis: true),
      for (final phone in [if (phones.length > 1) phones.last]) phone,
    ];
  });

  @override
  AutoBackupState state = AutoBackupState.off;
  @override
  String? server;
  @override
  bool hasPassword = false;
  @override
  bool isOpen = false;
  @override
  bool isBusy = false;
  @override
  DateTime? savedAt;
  @override
  bool hasUnsaved = false;
  @override
  AutoBackupIssue? issue;
  @override
  MuchDeleted? question;
  @override
  bool needsUpdate = false;
  @override
  int damaged = 0;
  @override
  bool hasOtherData = false;
  @override
  List<SavingPhone> phones = const [];
  @override
  bool canGoBack = false;
  @override
  bool remembers = false;

  @override
  Future<void> look() async => moments.add('look');

  @override
  Future<void> saveNow() async {
    calls.add('saveNow');
    change(() {
      if (issue == null) savedAt = now();
      hasUnsaved = issue != null;
    });
  }

  @override
  Future<void> answer({required bool deletes}) async {
    calls.add('answer $deletes');
    change(() => question = null);
  }

  @override
  AutoBackupSetup setUp() => SampleAutoBackupSetup(this);

  @override
  Future<void> turnOff() async {
    calls.add('turnOff');
    change(() {
      remembers = state == AutoBackupState.on;
      state = AutoBackupState.off;
      server = null;
    });
  }

  @override
  Future<void> forget() async {
    calls.add('forget');
    change(() => remembers = false);
  }

  @override
  Future<GoBackEnd> goBack({bool mayLose = false}) async {
    calls.add('goBack $mayLose');
    if (!mayLose && wentBack != GoBackEnd.done) return wentBack;
    change(() {
      state = AutoBackupState.off;
      canGoBack = false;
    });
    return GoBackEnd.done;
  }

  @override
  Future<List<SavedDay>> days() async => saved ?? (throw StateError('offline'));

  @override
  Future<({BackupResult result, OpenBackup? backup})> openDay(SavedDay day) {
    calls.add('openDay ${day.id}');
    return openBackup();
  }

  @override
  void addQuietPlace(ValueGetter<bool> isQuiet) => _quiet.add(isQuiet);
  @override
  void removeQuietPlace(ValueGetter<bool> isQuiet) => _quiet.remove(isQuiet);
  @override
  void becameQuiet() => moments.add('becameQuiet');
  @override
  void appShown() => moments.add('appShown');
  @override
  void appHidden() => moments.add('appHidden');
}

/// Says what its store was told to say.
// policy: allow-public-api a test looks at what was typed.
class SampleAutoBackupSetup implements AutoBackupSetup {
  SampleAutoBackupSetup(this._store);
  final SampleAutoBackup _store;

  static const password = 'correct horse';
  static const recovery = 'AAAA BBBB CCCC DDDD EEEE FFFF GGGG HHHH';

  void _note(String call) => _store.calls.add(call);

  @override
  ({String address, String name})? get before =>
      _store.server == null ? null : (address: _store.server!, name: 'sam');

  @override
  AutoBackupIssue? get issue => _store.setUpIssue;

  @override
  Future<ServerAnswer> connect({
    required String address,
    required String name,
    required String password,
    bool isNearFine = false,
  }) async {
    _note('connect $address $name $password $isNearFine');
    return isNearFine && _store.answered is AddressIsOpen
        ? const ServerReached([])
        : _store.answered;
  }

  @override
  Future<ServerAnswer> connectAgain() async {
    _note('connectAgain');
    return _store.answered;
  }

  @override
  Future<UnlockEnd> unlock(FoundData data, String typed) async {
    _note('unlock ${data.id}');
    return typed == password || typed == recovery
        ? UnlockEnd.open
        : UnlockEnd.wrong;
  }

  @override
  Future<String> protect(String password) async {
    _note('protect $password');
    return recovery;
  }

  JoinEnd _end(String call) {
    _note(call);
    final end = _store.ends.isEmpty ? JoinEnd.done : _store.ends.removeAt(0);
    if (end == JoinEnd.done) _store.turnOn();
    return end;
  }

  @override
  Future<JoinEnd> begin() async => _end('begin');

  @override
  Future<({JoinPreview? preview, JoinEnd end})> preview(FoundData data) async {
    _note('preview ${data.id}');
    final end = _store.previewEnd;
    return (preview: end == JoinEnd.done ? _store.preview : null, end: end);
  }

  @override
  Future<JoinEnd> join({bool phoneCounts = false, bool? deletes}) async =>
      _end('join $phoneCounts $deletes');

  @override
  MuchDeleted? get question => _store.joinQuestion;
  @override
  JoinPreview? get changed => _store.preview;

  @override
  Future<JoinEnd> goOn(FoundData data) async => _end('goOn ${data.id}');
  @override
  Future<JoinEnd> keep() async => _end('keep');
}
