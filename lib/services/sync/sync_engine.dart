import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:logging/logging.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/exercise_pictures.dart';
import '../secret_store.dart';
import 'book_lock.dart';
import 'brake.dart';
import 'envelope.dart';
import 'file_name.dart';
import 'phone_book.dart';
import 'place.dart';
import 'safety_copies.dart';
import 'state_file.dart';
import 'sync_pictures.dart';
import 'sync_store.dart';
import 'thinning.dart';

/// Where the id of this phone is kept, outside of the database: a database
/// that is copied to another phone must not take it along.
// policy: allow-public-api filled by the keychain and the keystore.
abstract interface class SyncIdentity {
  Future<String?> read();
  Future<void> keep(String writer);
}

/// What the engine needs from the app around it.
// policy: allow-public-api every one is replaced in a test.
final class SyncSurroundings {
  const SyncSurroundings({
    required this.database,
    required this.identity,
    required this.seal,
    required this.now,
    required this.newId,
    required this.phone,
    required this.app,
    required this.isWorkoutRunning,
    required this.mayShow,
    this.pictures,
    this.onShown,
    this.onStep,
    this.copies = _copiesOf,
    this.openFile = _openFile,
  });

  final Future<Database> Function() database;

  /// The copies of the database that is open at a path.
  final CopyKeeper Function(String path) copies;

  /// Opens the database in another file.
  final Future<Database> Function(String path) openFile;
  final SyncIdentity identity;

  /// What opens the files of a book with a password, or null if the key is not
  /// on this phone.
  final Future<BookSeal?> Function(String book, BookLock lock) seal;
  final DateTime Function() now;

  /// 16 random letters and digits.
  final String Function() newId;

  /// The name of the phone, for the person.
  final String phone;
  final String app;
  final bool Function() isWorkoutRunning;

  /// Whether the tables may change now. An open page keeps a plan in memory and
  /// would write it over the change.
  final bool Function() mayShow;

  /// Where the pictures of this phone are. Without it none is sent or fetched.
  final Future<ExercisePictures> Function()? pictures;

  /// Called each time the tables were changed or pictures came, so that the
  /// stores read again.
  /// The run goes on after it and can still fail.
  final Future<void> Function()? onShown;

  /// Called between the steps, so that a test can stop the app there. Within a
  /// transaction nothing else reaches the database.
  final Future<void> Function({required bool isInTransaction})? onStep;

  static CopyKeeper _copiesOf(String path) => SafetyCopies.of(path);

  static Future<Database> _openFile(String path) =>
      openDatabase(path, singleInstance: false);
}

// policy: allow-public-api what a run came to.
enum SyncOutcome {
  /// Both sides have everything.
  done,

  /// Something came that is not in the tables yet.
  waitsToShow,

  /// A person has to answer [SyncReport.question] first.
  asks,

  /// The app was used all the time, or the phone did not give out its secrets
  /// yet. The next run goes on.
  unfinished,

  /// Nothing happens while a workout is running.
  workout,

  /// What came could not be shown. The tables are as before.
  notShown,

  /// There is a password, and this phone does not have the key. It has to be
  /// typed again. Nothing was read or sent.
  locked,

  /// The phone gives out no secrets, and waiting did not help. Typing all of
  /// them again does.
  noSecrets,

  /// The sync was turned off.
  off,
}

// policy: allow-public-api what a run came to.
final class SyncReport {
  const SyncReport(
    this.outcome, {
    this.question,
    this.gone = const {},
    this.isChanged = false,
    this.hasOtherBook = false,
    this.needsUpdate = false,
    this.damaged = 0,
    this.pictures = noPictures,
  });

  final SyncOutcome outcome;
  final BrakeQuestion? question;

  /// The keys of what is gone from the tables.
  final Set<String> gone;

  /// Whether the tables changed, so that the stores have to read again.
  final bool isChanged;

  /// The place also holds the data of somebody else, or of a second start.
  final bool hasOtherBook;

  /// Another phone has a newer app, whose changes this one cannot read.
  final bool needsUpdate;

  /// Files in the place that cannot be read, or not all of them.
  final int damaged;

  /// The training is safe without them, so a run is done also if they are not.
  final PicturesDone pictures;
}

final class _WorkoutStarted implements Exception {
  const _WorkoutStarted();
}

final class _Closed implements Exception {
  const _Closed();
}

final class _KeyMissing implements Exception {
  const _KeyMissing();
}

final class _PageOpened implements Exception {
  const _PageOpened();
}

typedef _Listed = Listed;

// policy: allow-public-api an engine here, or one in an isolate of its own.
abstract interface class SyncRunner {
  /// Callers that ask while a run is going on get that one. [isByHand] is for
  /// a person who waits for the answer.
  Future<SyncReport> run({
    BrakeQuestion? asked,
    BrakeAnswer? answer,
    bool isByHand = false,
  });

  /// Before the sync tables go away or the whole database is replaced. A run
  /// that is going on stops at its next step, and nothing runs afterwards.
  Future<void> close();
}

/// Makes this phone and a place have the same.
///
/// Every step can fail or be the last one before the app is closed. What is in
/// the database then is still true, and the next run goes on from there.
// policy: allow-public-api the one entry to the sync.
final class SyncEngine implements SyncRunner {
  SyncEngine(this.place, this._around, {this.keeping = const Keeping()});

  final Place place;
  final SyncSurroundings _around;
  final Keeping keeping;
  final _logger = Logger('SyncEngine');
  Future<SyncReport>? _running;

  /// For the length of a run.
  BookSeal? _seal;

  /// What a run did to the tables so far.
  var _isChanged = false;
  final _gone = <String>{};
  var _hasSent = false;
  var _isByHand = false;
  var _isClosed = false;

  /// How often a run starts again because the app was used meanwhile.
  static const _tries = 3;

  /// A copied phone can write under the same id as this one. So a few files of
  /// a phone are read, and not only the last.
  static const _filesOfOnePhone = 5;

  /// After so many runs and so long, a phone without its secrets is not only
  /// waiting to be unlocked.
  static const _mostShutRuns = 3;
  static const _mostShutTime = Duration(days: 1);

  /// Makes the sync tables of a phone that keeps the data of [book]. What was
  /// known of another one goes.
  static Future<void> begin(
    SyncSurroundings around, {
    required String book,
    BookLock? lock,
  }) async {
    final db = await around.database();
    final writer = around.newId();
    await around.identity.keep(writer);
    await db.transaction((txn) async {
      await SyncStore.dropTurnedOff(txn);
      await SyncStore.create(txn);
      await SyncStore.write(txn, SyncValue.book, book);
      if (lock != null) {
        await SyncStore.write(txn, SyncValue.lock, jsonEncode(lock.toJson()));
      }
      await SyncStore.write(txn, SyncValue.writer, writer);
      await SyncStore.write(txn, SyncValue.writers, writer);
    });
  }

  /// Notes what was changed on this phone, with the time of now. It needs no
  /// network, no secrets and no sync that is on: a change of March must not win
  /// over one of April because the phone was away until May.
  // policy: allow-public-api called at moments when something was changed.
  static Future<void> note(SyncSurroundings around) async {
    if (around.isWorkoutRunning()) return;
    final db = await around.database();
    if (!await SyncStore.exists(db)) return;
    // Much that is gone is asked about by the next run.
    await db.transaction(
      (txn) async => (await PhoneBook.open(txn)).note(now: around.now()),
    );
  }

  /// Puts the key behind another password, see [BookLock.withPassword].
  // policy: allow-public-api a person can change the password.
  Future<void> setLock(BookLock lock) async {
    final db = await _around.database();
    await db.transaction((txn) async {
      await (await PhoneBook.open(txn)).setLock(lock, _around.now());
    });
  }

  @override
  Future<SyncReport> run({
    BrakeQuestion? asked,
    BrakeAnswer? answer,
    bool isByHand = false,
  }) {
    _isByHand |= isByHand;
    return _running ??= _run(asked, answer).whenComplete(() {
      _running = null;
      _isByHand = false;
    });
  }

  Future<SyncReport> _run(BrakeQuestion? asked, BrakeAnswer? answer) async {
    _isChanged = false;
    _gone.clear();
    _hasSent = false;
    try {
      if (await SyncStore.turnedOffBook(await _around.database()) != null) {
        return const SyncReport(SyncOutcome.off);
      }
      for (var i = 0; i < _tries; i++) {
        final report = await _once(asked, answer);
        if (report != null) return report;
      }
      return const SyncReport(SyncOutcome.unfinished);
    } on _WorkoutStarted {
      return const SyncReport(SyncOutcome.workout);
    } on SecretsUnavailable {
      return SyncReport(await secretsFailed(_around, isByHand: _isByHand));
    } on _KeyMissing {
      return const SyncReport(SyncOutcome.locked);
    } on _Closed {
      return const SyncReport(SyncOutcome.off);
    }
  }

  /// What to say when the phone gave out no secrets, here or before a run could
  /// begin. It can be waiting to be unlocked, or be broken for good.
  // policy: allow-public-api also asked where the login cannot be read.
  static Future<SyncOutcome> secretsFailed(
    SyncSurroundings around, {
    bool isByHand = false,
  }) async {
    final db = await around.database();
    final now = around.now().millisecondsSinceEpoch;
    final noted = (await SyncStore.readValues(db))[SyncValue.shut]?.split(' ');
    var [since, runs] = [
      ...?noted?.map(int.parse),
      if (noted == null) ...[now, 0],
    ];
    // The clock was wrong then, or is now.
    if (since > now) since = now;
    runs++;
    await SyncStore.write(db, SyncValue.shut, '$since $runs');
    final isLong = now - since > _mostShutTime.inMilliseconds;
    return isByHand || isLong && runs >= _mostShutRuns
        ? SyncOutcome.noSecrets
        : SyncOutcome.unfinished;
  }

  /// Null for a book without a password. Its files are open.
  Future<BookSeal?> _sealFor(Map<SyncValue, String> values) async {
    try {
      final lock = PhoneBook.lockIn(values);
      if (lock == null) return null;
      final seal = await _around.seal(values[SyncValue.book]!, lock);
      if (seal != null) return seal;
    } on FormatException {
      // Written again once the password was typed.
    }
    throw const _KeyMissing();
  }

  @override
  Future<void> close() async {
    _isClosed = true;
    try {
      await _running;
    } catch (_) {
      // Whoever started it hears of that.
    }
  }

  Future<void> _step({bool isInTransaction = false}) async {
    await _around.onStep?.call(isInTransaction: isInTransaction);
    if (_isClosed) throw const _Closed();
    if (_around.isWorkoutRunning()) throw const _WorkoutStarted();
  }

  Future<T> _change<T>(
    Future<T> Function(PhoneBook book) change, {
    bool isShowing = false,
  }) async {
    final db = await _around.database();
    final result = await db.transaction((txn) async {
      final result = await change(await PhoneBook.open(txn));
      await _step(isInTransaction: true);
      // Taken back if the person went to such a page meanwhile.
      if (isShowing && !_around.mayShow()) throw const _PageOpened();
      return result;
    });
    await _step();
    return result;
  }

  late final _pictures = SyncPictures(place, _around, _step);

  /// Null if something was changed meanwhile and has to be sent first.
  Future<SyncReport?> _once(BrakeQuestion? asked, BrakeAnswer? answer) async {
    await _step();
    await _pictures.adopt();
    final here = await _change((book) async {
      await book.forgetBadFiles(StateFile.format, _around.app);
      return book.note(now: _around.now(), asked: asked, answer: answer);
    });
    // What a person wants back does not wait for the network.
    if (here == null && answer == BrakeAnswer.keep) {
      await _tryShow(asked, answer);
    }
    _seal = await _sealFor(await _values());
    final listed = await _list();
    await _takeOwnId(listed);
    await _noteOpened();
    await _lookAtLast(listed);
    // First what is only here, so that it is safe before anything replaces it.
    await _sendIfNeeded(listed);
    final found = await _readNew(listed);
    if (here == null && found.isEmpty && !await _hasToShow()) {
      // As most runs end. Comparing all rows again would find nothing.
      return _finish(null, _nothingShown, listed);
    }
    if (!await _change((book) => _take(book, found))) return null;

    final (:shown, :isRefused) = here == null
        ? await _tryShow(asked, answer)
        : (shown: null, isRefused: false);
    await _sendIfNeeded(listed);
    return _finish(
      here ?? shown?.question,
      shown,
      listed,
      isRefused: isRefused,
    );
  }

  Future<({ShowResult? shown, bool isRefused})> _tryShow(
    BrakeQuestion? asked,
    BrakeAnswer? answer,
  ) async {
    try {
      final shown = await _show(asked, answer);
      if (shown != null) {
        _isChanged |= shown.isChanged;
        _gone.addAll(shown.gone);
        if (shown.isChanged) await _tell();
      }
      return (shown: shown, isRefused: false);
    } on NotShown catch (error) {
      _logger.severe('Could not show what came: $error');
    } on DatabaseException catch (error) {
      _logger.severe('Could not show what came: ${error.getResultCode()}');
    }
    return (shown: null, isRefused: true);
  }

  /// The change is there, whatever happens to the pages.
  Future<void> _tell() async {
    try {
      await _around.onShown?.call();
    } catch (error, stackTrace) {
      _logger.severe('Could not read what was shown', error, stackTrace);
    }
  }

  static const _nothingShown = (
    question: null,
    gone: <String>{},
    isChanged: false,
  );

  Future<bool> _hasToShow() async =>
      (await _values()).containsKey(SyncValue.toShow);

  Future<_Listed> _list() async {
    final listed = <String, Set<int?>>{};
    for (final (:name, :size) in await place.list()) {
      (listed[name] ??= {}).add(size);
    }
    await _step();
    return listed;
  }

  Future<Map<String, SyncFile>> _files() async =>
      SyncStore.readFiles(await _around.database());

  Future<Map<SyncValue, String>> _values() async =>
      SyncStore.readValues(await _around.database());

  /// Two phones must not write under one id. If another one does, because it is
  /// a copy of this phone, this one takes a new id and sends everything again.
  Future<void> _takeOwnId(_Listed listed) async {
    final values = await _values();
    final writer = values[SyncValue.writer]!;
    final files = await _files();
    final isCopied = listed.keys.any(
      (name) =>
          StateName.parse(name)?.writer == writer && !files.containsKey(name),
    );
    if (!isCopied && await _around.identity.read() == writer) return;
    final next = _around.newId();
    await _around.identity.keep(next);
    await _step();
    await _change((book) async {
      await book.takeWriter(next);
    });
  }

  /// All secrets could be read again.
  Future<void> _noteOpened() async {
    if (!(await _values()).containsKey(SyncValue.shut)) return;
    await SyncStore.write(await _around.database(), SyncValue.shut, null);
  }

  /// Where no sizes are listed, only reading shows that the last file of this
  /// phone was damaged since. It is then taken as gone.
  Future<void> _lookAtLast(_Listed listed) async {
    final last = (await _values())[SyncValue.verified];
    if (last == null || !(listed[last]?.contains(null) ?? false)) return;
    try {
      StateFile.decode(last, await place.read(last), seal: _seal);
    } on BadFile {
      listed.remove(last);
    } on PlaceError catch (error) {
      if (error.problem != PlaceProblem.gone) rethrow;
      listed.remove(last);
    }
    await _step();
  }

  Future<void> _sendIfNeeded(_Listed listed) async {
    final values = await _values();
    final files = await _files();
    final last = files[values[SyncValue.verified]];
    final isSafe =
        !values.containsKey(SyncValue.unsent) &&
        last != null &&
        _isWhole(last, listed) &&
        files.values.every((file) => !file.isNew || _isWhole(file, listed));
    if (!isSafe) await _send(listed);
  }

  /// Whether the place lists [file] as it was. Not every place says a size.
  static bool _isWhole(SyncFile file, _Listed listed) {
    final sizes = listed[file.name];
    return sizes != null &&
        (file.size == null ||
            sizes.contains(null) ||
            sizes.contains(file.size));
  }

  /// Sends the whole book as a new file. It counts once it was read back.
  Future<void> _send(_Listed listed) async {
    final (:name, :bytes, :changes) = await _change((book) async {
      final name = await book.nameFile(_around.now(), _around.newId());
      // Another password can have been chosen since this run began.
      final lock = PhoneBook.lockIn(book.values);
      return (
        name: name.text,
        bytes: StateFile.encode(
          name.text,
          PhoneState(
            book: name.book,
            writer: name.writer,
            phone: _around.phone,
            app: _around.app,
            saved: _around.now(),
            parts: book.book,
          ),
          seal: lock == null ? null : _seal!.withLock(lock),
        ),
        changes: book.values[SyncValue.changes],
      );
    });
    await place.write(name, bytes);
    await _step();
    await _expectStored(name, bytes);
    await _step();
    await _change(
      (book) => book.setSent(
        name,
        bytes.length,
        now: _around.now(),
        changes: changes,
      ),
    );
    listed[name] = {bytes.length};
    _hasSent = true;
  }

  /// A place can say that it stored a file and not have done it.
  Future<void> _expectStored(String name, Uint8List bytes) async {
    try {
      if (listEquals(await place.read(name), bytes)) return;
    } on PlaceError catch (error) {
      if (error.problem != PlaceProblem.gone) rethrow;
    }
    throw const PlaceError(PlaceProblem.strange);
  }

  Future<List<_Found>> _readNew(_Listed listed) async {
    final values = await _values();
    final files = await _files();
    final byWriter = <String, List<String>>{};
    for (final name in listed.keys) {
      final parsed = StateName.parse(name);
      if (parsed?.book != values[SyncValue.book]) continue;
      (byWriter[parsed!.writer] ??= []).add(name);
    }
    return [
      for (final names in byWriter.values)
        ...await _readOfPhone(names..sort(), files, listed),
    ];
  }

  /// Every file holds all of its phone, so the newest whole ones are enough.
  Future<List<_Found>> _readOfPhone(
    List<String> names,
    Map<String, SyncFile> files,
    _Listed listed,
  ) async {
    bool isRead(String name) => switch (files[name]?.state) {
      FileState.mine ||
      FileState.seen ||
      FileState.partly ||
      FileState.deleted => true,
      _ => false,
    };
    final most = names.any(isRead) ? _filesOfOnePhone : 1;
    final found = <_Found>[];
    for (final name in names.reversed) {
      if (isRead(name)) continue;
      // One before a file of which some parts could not be read may have them.
      if (found.where((one) => one.isWhole).length >= most ||
          found.length >= _filesOfOnePhone) {
        found.last.older.add(name);
        continue;
      }
      if (_isKnownBad(files[name], listed[name]!)) continue;
      final one = await _readFile(name, listed[name]!);
      if (one != null) found.add(one..isLatest = name == names.last);
    }
    return found;
  }

  static bool _isKnownBad(SyncFile? file, Set<int?> sizes) =>
      switch (file?.state) {
        FileState.broken => sizes.contains(file!.size),
        // Only an update helps, see [PhoneBook.forgetBadFiles].
        FileState.tooNew => true,
        _ => false,
      };

  Future<_Found?> _readFile(String name, Set<int?> sizes) async {
    final Uint8List bytes;
    try {
      bytes = await place.read(name);
    } on PlaceError catch (error) {
      // Its phone can remove an old file at any time.
      if (error.problem == PlaceProblem.gone) return null;
      rethrow;
    }
    await _step();
    FileState? bad;
    try {
      final state = StateFile.decode(name, bytes, seal: _seal);
      final parsed = StateName.parse(name)!;
      if (state.book == parsed.book && state.writer == parsed.writer) {
        return _Found(name, bytes.length, state, isWhole: state.skipped == 0);
      }
      bad = FileState.broken;
    } on BadFile {
      // Only what is damaged in the place. An answer can also be cut off.
      if (sizes.contains(bytes.length)) bad = FileState.broken;
    } on TooNewFile {
      bad = FileState.tooNew;
    }
    if (bad != null) await _noteBad(SyncFile(name, bad, size: bytes.length));
    return null;
  }

  Future<void> _noteBad(SyncFile file) async {
    await SyncStore.writeFile(await _around.database(), file);
    await _step();
  }

  /// Takes what was read into the book. False if something was changed on this
  /// phone since: that has to be sent before it can be replaced.
  Future<bool> _take(PhoneBook book, List<_Found> found) async {
    await book.note(now: _around.now());
    if (book.isUnsent) return false;
    for (final one in found) {
      await book.takeFile(
        one.name,
        one.size,
        one.state.parts,
        phone: one.state.phone,
        lock: one.state.lock,
        older: one.older,
        isLatest: one.isLatest,
        isWhole: one.isWhole,
      );
    }
    return true;
  }

  /// Null while it has to wait.
  Future<ShowResult?> _show(BrakeQuestion? asked, BrakeAnswer? answer) async {
    try {
      return await _change(isShowing: true, (book) async {
        // Asked in the next run if a lot is gone since.
        final here = await book.note(now: _around.now());
        if (here != null) return null;
        return book.show(
          now: _around.now(),
          newId: _around.newId,
          asked: asked,
          answer: answer,
        );
      });
    } on _PageOpened {
      return null;
    }
  }

  /// Files of this phone that never arrived whole.
  Future<void> _removeHalfFiles(_Listed listed) async {
    final verified = (await _values())[SyncValue.verified];
    final db = await _around.database();
    for (final file in (await _files()).values) {
      final isHalf = file.state == FileState.mine && file.size == null;
      if (!isHalf || !listed.containsKey(file.name)) continue;
      if (verified == null || file.name.compareTo(verified) > 0) continue;
      await place.delete(file.name);
      await _step();
      await SyncStore.writeFile(
        db,
        file.copyWith(
          state: FileState.deleted,
          day: SyncStore.dayIn(await _values()),
        ),
      );
    }
  }

  /// At once this is much for a place, and nothing is in a hurry.
  static const _mostThinned = 10;

  /// How many days a file that is gone stays known, as a place can go on to
  /// list it for a while.
  static const _goneFor = 60;

  /// Removes what is not needed of the past. Only a run that has just read back
  /// its own newest file does that, and only with files that this phone sent
  /// under its present id. All that it cannot tell for sure stays.
  Future<void> _thin(_Listed listed) async {
    if (!_hasSent) return;
    final values = await _values();
    final files = await _files();
    final db = await _around.database();
    final last = files[values[SyncValue.verified]];
    if (last == null || !_isWhole(last, listed)) return;
    final today = SyncStore.dayIn(values);
    final spare = keeping.spare(
      files.values.where(
        (file) =>
            file.state == FileState.mine &&
            file.size != null &&
            _isWhole(file, listed) &&
            StateName.parse(file.name)?.writer == values[SyncValue.writer],
      ),
      today: today,
      verified: last.name,
    );
    try {
      for (final file in spare.take(_mostThinned)) {
        await place.delete(file.name);
        await _step();
        await SyncStore.writeFile(
          db,
          file.copyWith(state: FileState.deleted, day: today),
        );
      }
    } on PlaceError catch (error) {
      _logger.info('Old files stay for now: $error');
    }
    for (final file in files.values) {
      final isGone =
          !listed.containsKey(file.name) &&
          !file.isNew &&
          file.name != last.name &&
          today - file.day >= _goneFor &&
          StateName.parse(file.name) != null;
      if (isGone) await SyncStore.forgetFile(db, file.name);
    }
  }

  Future<SyncReport> _finish(
    BrakeQuestion? question,
    ShowResult? shown,
    _Listed listed, {
    bool isRefused = false,
  }) async {
    await _removeHalfFiles(listed);
    await _thin(listed);
    final own = (await _values())[SyncValue.book]!;
    // Last, as they can take long and matter least.
    final pictures = await _pictures.sync(listed, book: own, seal: _seal);
    if (pictures.arrived > 0 && _around.mayShow()) await _tell();
    final files = await _files();
    int count(FileState state) => listed.keys
        .where((name) => files[name]?.state == state)
        .where((name) => StateName.parse(name) != null)
        .length;
    return SyncReport(
      isRefused
          ? SyncOutcome.notShown
          : question != null
          ? SyncOutcome.asks
          : shown == null
          ? SyncOutcome.waitsToShow
          : SyncOutcome.done,
      question: question,
      gone: {..._gone},
      isChanged: _isChanged,
      hasOtherBook: listed.keys.any(
        (name) => (StateName.parse(name)?.book ?? own) != own,
      ),
      needsUpdate: count(FileState.tooNew) > 0,
      damaged: count(FileState.broken) + count(FileState.partly),
      pictures: pictures,
    );
  }
}

/// A file that was read, and the older ones of its phone that need not be.
final class _Found {
  _Found(this.name, this.size, this.state, {required this.isWhole});

  final String name;
  final int size;
  final PhoneState state;

  /// Whether this version could read every part.
  final bool isWhole;
  final older = <String>[];

  /// Whether every phone that sees the place reads this one.
  var isLatest = false;
}
