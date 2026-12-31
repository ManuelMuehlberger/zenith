import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:sqflite/sqflite.dart';

import '../../domain/backup_contents.dart';
import '../merge/merge_plan.dart';
import '../merge/merge_rows.dart';
import '../merge/read_rows.dart';
import 'book_lock.dart';
import 'brake.dart';
import 'differences.dart';
import 'envelope.dart';
import 'file_name.dart';
import 'first_join.dart';
import 'part.dart' as parts show join;
import 'part.dart' hide join;
import 'phone_book.dart';
import 'phone_parts.dart';
import 'place.dart';
import 'show_target.dart';
import 'show_writes.dart';
import 'stamp.dart';
import 'state_file.dart';
import 'sync_engine.dart';
import 'sync_schema.dart';
import 'sync_store.dart';

/// Data that lies in a place, when it was last saved by the clock of its phone.
/// [isLocked] is null if no file of it is whole.
// policy: allow-public-api what a person can join.
typedef FoundBook = ({
  String book,
  int phones,
  bool? isLocked,
  DateTime savedAt,
});

// policy: allow-public-api what a person is told before joining.
enum JoinProblem {
  /// There is no file of this book.
  nothing,

  /// There are files, but no phone has a whole one, or the key is another one.
  damaged,

  /// An app that is too new for this one wrote something. Joining without it
  /// would not be complete.
  tooNew,
}

/// The data of the place cannot be joined.
// policy: allow-public-api the only refusal of an offer.
final class CannotJoin implements Exception {
  const CannotJoin(this.problem);
  final JoinProblem problem;
  @override
  String toString() => 'CannotJoin: ${problem.name}';
}

/// What counts where both sides have something.
// policy: allow-public-api what a person can choose after restoring a backup.
enum JoinWay {
  /// Both sides keep what they have, and get what the other one has.
  together,

  /// All phones get what this phone has, and nothing else. It is for a person
  /// who has just restored a backup and wants that everywhere.
  phoneCounts,
}

/// What joining would bring, before anything is changed.
// policy: allow-public-api shown to the person, who then says yes.
final class JoinOffer {
  JoinOffer._({
    required this.book,
    required this.contents,
    required this.differs,
    required this.phones,
    required this.damaged,
    required String writer,
    required BookSeal? seal,
    required Book place,
    required List<StateName> read,
    required Map<String, String> phone,
  }) : _writer = writer,
       _seal = seal,
       _place = place,
       _read = read,
       _phone = phone;

  final String book;

  /// `onlyInBackup` is what this phone adds, and `onlyOnPhone` what it gets.
  final BackupContents contents;

  /// Where the place counts with [JoinWay.together], though this phone has
  /// something else.
  final Differences differs;

  /// Who wrote the files, and when by their clocks.
  final List<({String id, String name, DateTime saved})> phones;

  /// Whether a password is needed to read the place.
  bool get isLocked => _seal != null;

  /// Files that are not whole. An older one of the same phone was read instead.
  final int damaged;

  /// What this phone is called from now on.
  final String _writer;
  final BookSeal? _seal;
  final Book _place;
  final List<StateName> _read;

  /// What the phone had when the offer was made. Another offer is needed once
  /// that has changed.
  final Map<String, String> _phone;

  /// The file with that in the place, once it is there.
  String? _before;
}

// policy: allow-public-api what joining came to.
enum JoinOutcome {
  done,

  /// A person has to answer [JoinResult.question] first.
  asks,

  /// Something was changed on the phone since the offer. There is a new one.
  changed,

  /// Nothing happens while a workout is running.
  workout,
}

// policy: allow-public-api what joining came to.
final class JoinResult {
  const JoinResult(this.outcome, {this.question, this.offer});

  final JoinOutcome outcome;
  final BrakeQuestion? question;

  /// To go on with, unless it is done.
  final JoinOffer? offer;
}

/// Leaves a transaction with everything as it was.
final class _Back implements Exception {
  const _Back(this.outcome, [this.question]);
  final JoinOutcome outcome;
  final BrakeQuestion? question;
}

/// Turns the sync on and off. Unlike a run of the sync, joining does not look
/// whether a page is open: it is started from the page of the sync.
// policy: allow-public-api what the page of the sync calls.
final class SyncSetup {
  SyncSetup(this.place, this._around);

  final Place place;
  final SyncSurroundings _around;

  /// The files of a phone that are tried until one is whole.
  static const _mostTries = 5;

  /// Everything that somebody keeps in the place. Usually that is one book, or
  /// none, and then this phone begins one with [SyncEngine.begin].
  Future<List<FoundBook>> look() async {
    final listed = await place.list();
    final books = {
      for (final (:name, size: _) in listed) ?StateName.parse(name)?.book,
    };
    return [
      for (final book in books.toList()..sort())
        await _lookAt(book, newestFirst(listed, book)),
    ];
  }

  Future<FoundBook> _lookAt(String book, List<StateName> names) async {
    bool? isLocked;
    for (final name in names.take(_mostTries)) {
      try {
        isLocked = StateFile.isLocked(name.text, await place.read(name.text));
        break;
      } on BadFile {
        // Another one can be whole.
      } on TooNewFile {
        break;
      } on PlaceError catch (error) {
        if (error.problem != PlaceProblem.gone) rethrow;
      }
    }
    final phones = {for (final name in names) name.writer}.length;
    return (
      book: book,
      phones: phones,
      isLocked: isLocked,
      savedAt: names.first.savedAt,
    );
  }

  /// Whether this phone was synced with [book] before the sync was turned off.
  /// Then it is not joined but goes on, see [goOn].
  Future<bool> remembers(String book) async =>
      await SyncStore.turnedOffBook(await _around.database()) == book;

  /// Turns the sync on again. The next run finds what was changed and deleted
  /// here in the meantime, as on a phone that was away, and asks as always.
  Future<void> goOn(String book, {BookSeal? seal}) async {
    if (!await remembers(book)) throw StateError('Not known: join it');
    final db = await _around.database();
    final values = await SyncStore.readValues(db);
    // Forgotten when it was turned off. A copy of this phone that goes on as
    // well is found by its files.
    await _around.identity.keep(values[SyncValue.writer]!);
    await _step();
    await db.transaction((txn) async {
      await (await PhoneBook.open(txn)).takeLock(seal?.lock);
      await SyncStore.write(txn, SyncValue.isOff, null);
      await _step(isInTransaction: true);
    });
    await _step();
  }

  /// Reads what is in the place and works out what joining would do. Nothing is
  /// changed on either side. Throws a [CannotJoin] or a [PlaceError].
  Future<JoinOffer> offer(String book, {BookSeal? seal}) async {
    // Joining would take back what was changed here since.
    if (await remembers(book)) throw StateError('Known: go on instead');
    final byWriter = <String, List<StateName>>{};
    final listed = await place.list();
    for (final name in newestFirst(listed, book)) {
      (byWriter[name.writer] ??= []).add(name);
    }
    if (byWriter.isEmpty) throw const CannotJoin(JoinProblem.nothing);
    final read = <StateName>[];
    final states = <PhoneState>[];
    var damaged = 0;
    for (final names in byWriter.values) {
      final (:state, :older, damaged: bad) = await _readOf(names, listed, seal);
      damaged += bad;
      if (state == null) continue;
      states.add(state);
      read.addAll(older);
    }
    if (states.isEmpty) throw const CannotJoin(JoinProblem.damaged);

    final together = <String, Part>{};
    var latest = seal;
    for (final state in states) {
      together.addAll(parts.join(together, state.parts, own: const {}).changes);
      final lock = state.lock;
      if (lock != null && lock.stamp.compareTo(latest!.lock.stamp) > 0) {
        latest = latest.withLock(lock);
      }
    }
    final phone = await (await _around.database()).transaction(_rowsOf);
    final writer = _around.newId();
    final plan = planJoin(
      place: together,
      phone: phone,
      stamp: _stampAfter(together, latest?.lock, writer),
    );
    return JoinOffer._(
      book: book,
      contents: plan.contents,
      differs: plan.differs,
      phones: [
        for (final state in states)
          (id: state.writer, name: state.phone, saved: state.saved),
      ]..sort((a, b) => b.saved.compareTo(a.saved)),
      damaged: damaged,
      writer: writer,
      seal: latest,
      place: together,
      read: read,
      phone: PhoneParts.of(phone).parts,
    );
  }

  static Future<Rows> _rowsOf(Transaction txn) =>
      readRows(txn, tables: syncedTables, partSize: SyncStore.rowsAtOnce);

  String _stampAfter(Book book, BookLock? lock, String writer) => Stamp.next(
    now: _around.now(),
    writer: writer,
    last: latestStamp(book, lock?.stamp),
  );

  /// The newest whole file of a phone holds all of the older ones, which are
  /// returned with it.
  Future<({PhoneState? state, List<StateName> older, int damaged})> _readOf(
    List<StateName> names,
    List<PlaceFile> listed,
    BookSeal? seal,
  ) async {
    var damaged = 0;
    for (final (index, name) in names.take(_mostTries).indexed) {
      Uint8List? bytes;
      try {
        bytes = await place.read(name.text);
        final state = StateFile.decode(name.text, bytes, seal: seal);
        if (state.skipped > 0) throw const TooNewFile();
        if (state.writer == name.writer) {
          return (state: state, older: names.sublist(index), damaged: damaged);
        }
        damaged++;
      } on BadFile {
        await _expectDamaged(name.text, bytes!, listed);
        damaged++;
      } on TooNewFile {
        throw const CannotJoin(JoinProblem.tooNew);
      } on PlaceError catch (error) {
        if (error.problem != PlaceProblem.gone) rethrow;
      }
    }
    return (state: null, older: const <StateName>[], damaged: damaged);
  }

  /// An older file must only count if the newer one is damaged, and not if just
  /// the answer was cut off. Then a person tries once more.
  Future<void> _expectDamaged(
    String name,
    Uint8List bytes,
    List<PlaceFile> listed,
  ) async {
    final sizes = {
      for (final file in listed)
        if (file.name == name) file.size,
    };
    if (sizes.contains(bytes.length)) return;
    if (sizes.contains(null) && listEquals(await place.read(name), bytes)) {
      return;
    }
    throw const PlaceError(PlaceProblem.strange);
  }

  /// Joins as offered. Either all of it happens or nothing does, whenever the
  /// app is closed. Throws a [NoSafetyCopy], a [NotShown] or a [PlaceError],
  /// and then nothing has happened.
  Future<JoinResult> join(
    JoinOffer offer, {
    JoinWay way = JoinWay.together,
    BrakeQuestion? asked,
    BrakeAnswer? answer,
  }) async {
    if (_around.isWorkoutRunning()) {
      return JoinResult(JoinOutcome.workout, offer: offer);
    }
    await _sendBefore(offer);
    await _step();
    await _around.identity.keep(offer._writer);
    await _step();
    final db = await _around.database();
    final copies = _around.copies(db.path);
    String? copy;
    final bool isChanged;
    try {
      isChanged = await db.transaction((txn) async {
        final (:plan, :isNew) = await _planAgain(txn, offer, way);
        // Nothing was written yet, so the file on the disk is whole.
        if (isNew) copy = await copies.make();
        await _step(isInTransaction: true);
        await _writeBook(txn, offer, plan, copy);
        return _show(txn, plan, asked, answer);
      });
    } catch (error) {
      if (copy case final copy?) await copies.remove(copy);
      if (error is! _Back) rethrow;
      return JoinResult(
        error.outcome,
        question: error.question,
        offer: error.outcome == JoinOutcome.changed
            ? await this.offer(offer.book, seal: offer._seal)
            : offer,
      );
    }
    if (copy != null) await copies.thin();
    if (isChanged) await _around.onShown?.call();
    return const JoinResult(JoinOutcome.done);
  }

  /// The plan of [offer], if the phone still has the same. It is new if it
  /// changes something that a person has on the phone.
  Future<({JoinPlan plan, bool isNew})> _planAgain(
    Transaction txn,
    JoinOffer offer,
    JoinWay way,
  ) async {
    if (await SyncStore.exists(txn) &&
        await SyncStore.turnedOffBook(txn) == null) {
      throw StateError('The sync is already on');
    }
    final rows = await _rowsOf(txn);
    final phone = PhoneParts.of(rows);
    if (!mapEquals(phone.parts, offer._phone)) {
      throw const _Back(JoinOutcome.changed);
    }
    final plan =
        switch (way) {
          JoinWay.together => planJoin,
          JoinWay.phoneCounts => planReplace,
        }(
          place: offer._place,
          phone: rows,
          stamp: _stampAfter(offer._place, offer._seal?.lock, offer._writer),
        );
    final target = ShowTarget(plan.book, phone);
    final isNew =
        hasOwnData(rows) && !ShowWrites(target, newId: _around.newId).isEmpty;
    return (plan: plan, isNew: isNew);
  }

  Future<bool> _show(
    Transaction txn,
    JoinPlan plan,
    BrakeQuestion? asked,
    BrakeAnswer? answer,
  ) async {
    final shown = await (await PhoneBook.open(txn)).show(
      now: _around.now(),
      newId: _around.newId,
      asked: asked,
      answer: answer,
      replaced: plan.replaced,
    );
    if (shown.question case final question?) {
      throw _Back(JoinOutcome.asks, question);
    }
    await _step(isInTransaction: true);
    if (_around.isWorkoutRunning()) throw const _Back(JoinOutcome.workout);
    return shown.isChanged;
  }

  Future<void> _step({bool isInTransaction = false}) async =>
      await _around.onStep?.call(isInTransaction: isInTransaction);

  /// What this phone has goes to the place before anything is joined, so that
  /// it can still be looked at when the phone is gone.
  Future<void> _sendBefore(JoinOffer offer) async {
    if (offer._before != null) return;
    final rows = await (await _around.database()).transaction(_rowsOf);
    final phone = PhoneParts.of(rows).parts;
    // Then another offer is made anyway.
    if (!mapEquals(phone, offer._phone) || !hasOwnData(rows)) return;
    final now = _around.now();
    final stamp = Stamp.next(now: now, writer: offer._writer);
    final name = StateName.of(
      book: offer.book,
      stamp: stamp,
      random: _around.newId(),
      kind: FileKind.before,
    ).text;
    final bytes = StateFile.encode(
      name,
      PhoneState(
        book: offer.book,
        writer: offer._writer,
        phone: _around.phone,
        app: _around.app,
        saved: now,
        parts: {
          for (final MapEntry(:key, :value) in phone.entries)
            key: Part(stamp, value),
        },
      ),
      seal: offer._seal,
    );
    await place.write(name, bytes);
    await _step();
    await _expectStored(name, bytes);
    offer._before = name;
  }

  Future<void> _expectStored(String name, Uint8List bytes) async {
    try {
      if (listEquals(await place.read(name), bytes)) return;
    } on PlaceError catch (error) {
      if (error.problem != PlaceProblem.gone) rethrow;
    }
    throw const PlaceError(PlaceProblem.strange);
  }

  static Future<void> _writeBook(
    Transaction txn,
    JoinOffer offer,
    JoinPlan plan,
    String? copy,
  ) async {
    // What was known of another book goes, but not before the copy was made.
    await SyncStore.dropTurnedOff(txn);
    await SyncStore.create(txn);
    await SyncStore.writeBook(txn, plan.book);
    final lock = offer._seal?.lock;
    final values = {
      SyncValue.book: offer.book,
      SyncValue.writer: offer._writer,
      SyncValue.writers: offer._writer,
      SyncValue.latest: latestStamp(plan.book, lock?.stamp),
      SyncValue.unsent: 1,
      SyncValue.changes: 1,
      SyncValue.lock: lock == null ? null : jsonEncode(lock.toJson()),
      SyncValue.phones: jsonEncode({
        for (final phone in offer.phones) phone.id: phone.name,
      }),
      SyncValue.safetyCopy: copy,
    };
    for (final MapEntry(:key, :value) in values.entries) {
      await SyncStore.write(txn, key, value);
    }
    for (final name in offer._read) {
      await SyncStore.writeFile(txn, SyncFile(name.text, FileState.seen));
    }
  }
}
