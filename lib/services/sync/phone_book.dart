import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../merge/read_rows.dart';
import 'amounts.dart';
import 'book_lock.dart';
import 'brake.dart';
import 'compare.dart';
import 'file_name.dart';
import 'part.dart';
import 'part_key.dart';
import 'part_values.dart';
import 'phone_parts.dart';
import 'show_target.dart';
import 'show_writes.dart';
import 'stamp.dart';
import 'sync_schema.dart';
import 'sync_store.dart';

/// The tables did not hold what the book says after it was shown. All of it is
/// taken back.
// policy: allow-public-api the showing stops, the saving goes on.
final class NotShown implements Exception {
  const NotShown(this.keys);

  /// Kinds only, as this gets into the log.
  final Set<String> keys;

  @override
  String toString() => 'NotShown: $keys';
}

/// The book of the phone and the tables of the app, within one transaction.
/// Whatever fails in it leaves both as they were.
// policy: allow-public-api all that the sync does to the database.
final class PhoneBook {
  PhoneBook._(this._txn, this.phone, this.book, this._shown, this.values);

  static Future<PhoneBook> open(Transaction txn) async => PhoneBook._(
    txn,
    await _readPhone(txn),
    await SyncStore.readBook(txn),
    await SyncStore.readShown(txn),
    await SyncStore.readValues(txn),
  );

  static Future<PhoneParts> _readPhone(Transaction txn) async => PhoneParts.of(
    await readRows(txn, tables: syncedTables, partSize: SyncStore.rowsAtOnce),
  );

  final Transaction _txn;
  PhoneParts phone;
  final Book book;
  Map<String, String> _shown;
  final Map<SyncValue, String> values;

  bool get isUnsent => values.containsKey(SyncValue.unsent);

  Set<String> get ownWriters => {...?values[SyncValue.writers]?.split(',')};

  /// Notes what was changed on the phone. If much is gone, that is not noted
  /// and has to be asked, unless the [answer] is for the same rows.
  Future<BrakeQuestion?> note({
    required DateTime now,
    BrakeQuestion? asked,
    BrakeAnswer? answer,
  }) async {
    final stamp = _nextStamp(now);
    Changes find(Deletions deletions, {Set<String> held = const {}}) =>
        Comparison(
          book: book,
          shown: _shown,
          phone: phone,
          stamp: stamp,
          deletions: deletions,
          held: held,
        ).find();

    final amounts = Amounts(phone: phone, other: _shown, isPhoneLater: true);
    final (:question, :isAnswered) = await _askFor(
      BrakeSide.here,
      amounts,
      plansNow: plansIn(phone.parts.keys),
      now: now,
      asked: asked,
    );
    final changes =
        question == null || isAnswered && answer == BrakeAnswer.delete
        ? find(Deletions.write)
        : find(
            isAnswered ? Deletions.restore : Deletions.wait,
            held: {...question.lost.keys},
          );
    await _write(changes.parts);
    await _writeShown(changes.shown);
    if (question != null) await setValue(SyncValue.toShow, 1);
    return isAnswered ? null : question;
  }

  /// Counts what has less than before, together with what was lost within the
  /// last day, and returns what has to be asked. Many small steps are as much as
  /// a large one. Once something was asked, it is asked until it is answered.
  Future<({BrakeQuestion? question, bool isAnswered})> _askFor(
    BrakeSide side,
    Amounts amounts, {
    required int plansNow,
    required DateTime now,
    BrakeQuestion? asked,
  }) async {
    final flag = side == BrakeSide.here
        ? SyncValue.asksHere
        : SyncValue.asksElsewhere;
    final wasAsked = values.containsKey(flag);
    if (amounts.drops.isEmpty) {
      if (wasAsked) await setValue(flag, null);
      return (question: null, isAnswered: false);
    }
    final losses = {
      for (final MapEntry(:key, value: loss) in (await SyncStore.readLosses(
        _txn,
        side.name,
      )).entries)
        // One of the future was noted while the clock was wrong.
        if (wasAsked || now.difference(loss.time) < brakeTime) key: loss,
    };
    for (final MapEntry(:key, value: drop) in amounts.drops.entries) {
      losses.putIfAbsent(key, () => (time: now, before: drop.before));
    }
    final lost = {
      for (final MapEntry(:key, value: loss) in losses.entries)
        if (amounts.amountNow(key) case final left
            when isLost(key, loss.before, left))
          key: left,
    };
    final pending = {
      for (final MapEntry(:key, :value) in lost.entries)
        if (amounts.drops.containsKey(key)) key: value,
    };
    final plansGone = lost.entries.where(
      (one) => kindOf(one.key) == planTable.kind && one.value == null,
    );
    final isAsked =
        pending.isNotEmpty &&
        (wasAsked ||
            isMuch(lost.keys, plansBefore: plansNow + plansGone.length));
    final question = isAsked
        ? BrakeQuestion(side, pending, earlier: lost.length - pending.length)
        : null;
    final isAnswered = question != null && (asked?.isSameAs(question) ?? false);
    await SyncStore.writeLosses(_txn, side.name, isAnswered ? {} : losses);
    if (wasAsked != (isAsked && !isAnswered)) {
      await setValue(flag, wasAsked ? null : 1);
    }
    return (question: question, isAnswered: isAnswered);
  }

  String _nextStamp(DateTime now) => Stamp.next(
    now: now,
    writer: values[SyncValue.writer]!,
    last: values[SyncValue.latest],
  );

  /// Changes of this phone, which have to be sent.
  Future<void> _write(Book changes) async {
    if (changes.isEmpty) return;
    await _put(changes);
    await _setUnsent();
  }

  /// Counted, as a file can be on its way that does not have it yet.
  Future<void> _setUnsent() async {
    await setValue(SyncValue.unsent, 1);
    final count = int.parse(values[SyncValue.changes] ?? '0') + 1;
    await setValue(SyncValue.changes, count);
  }

  Future<void> _put(Book changes) async {
    await SyncStore.writeBook(_txn, changes);
    book.addAll(changes);
    final latest = latestStamp(changes, values[SyncValue.latest]);
    if (latest != values[SyncValue.latest]) {
      await setValue(SyncValue.latest, latest);
    }
  }

  Future<void> _writeShown(Map<String, String> now) async {
    await SyncStore.writeShown(_txn, _shown, now);
    _shown = now;
  }

  Future<void> setValue(SyncValue key, Object? value) async {
    await SyncStore.write(_txn, key, value);
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = '$value';
    }
  }

  /// Another version of the app can understand more: files that could not be
  /// read are tried again, and the whole book is shown again.
  Future<void> forgetBadFiles(int format, String app) async {
    final version = '$format $app';
    if (values[SyncValue.version] == version) return;
    await SyncStore.tryFilesAgain(_txn);
    await setValue(SyncValue.toShow, 1);
    await setValue(SyncValue.version, version);
  }

  /// Locks everything with [lock] from now on, which holds the same key behind
  /// another password. The next file takes it to the other phones.
  Future<void> setLock(BookLock lock, DateTime now) async {
    final stamp = _nextStamp(now);
    await setValue(SyncValue.lock, jsonEncode(lock.withStamp(stamp).toJson()));
    await setValue(SyncValue.latest, stamp);
    await _setUnsent();
  }

  /// The [lock] of a file of another phone, where the password may have been
  /// changed since.
  Future<void> takeLock(BookLock? lock) async {
    final own = lockIn(values);
    if (lock == null || own == null) return;
    if (lock.stamp.compareTo(own.stamp) <= 0) return;
    await setValue(SyncValue.lock, jsonEncode(lock.toJson()));
    await setValue(
      SyncValue.latest,
      [
        lock.stamp,
        ?values[SyncValue.latest],
      ].reduce((a, b) => a.compareTo(b) > 0 ? a : b),
    );
  }

  /// Null without a password. Throws a [FormatException] if it is damaged.
  static BookLock? lockIn(Map<SyncValue, String> values) =>
      switch (values[SyncValue.lock]) {
        null => null,
        final text => BookLock.parse(jsonDecode(text)),
      };

  /// Writes under [writer] from now on. Everything has to be sent again: a phone
  /// that reads the files of the old id may have missed some of them.
  Future<void> takeWriter(String writer) async {
    await setValue(SyncValue.writer, writer);
    await setValue(SyncValue.writers, {...ownWriters, writer}.join(','));
    await setValue(SyncValue.verified, null);
    await setValue(SyncValue.unsent, 1);
  }

  /// A new name for a file of this phone. It is noted before the file is
  /// written, so that the phone knows it as its own whatever happens.
  Future<StateName> nameFile(DateTime now, String random) async {
    final stamp = _nextStamp(now);
    await setValue(SyncValue.latest, stamp);
    final name = StateName.of(
      book: values[SyncValue.book]!,
      stamp: stamp,
      random: random,
    );
    await SyncStore.writeFile(_txn, SyncFile(name.text, FileState.mine));
    return name;
  }

  int get _day => SyncStore.dayIn(values);

  /// The number of today, which is another one than that of any other date.
  Future<int> _countDay(DateTime now) async {
    final date = now.toIso8601String().split('T').first;
    if (values[SyncValue.day]?.split(' ').last != date) {
      await setValue(SyncValue.day, '${_day + 1} $date');
    }
    return _day;
  }

  /// The file [name] is whole in the place. [changes] is what was counted when
  /// it was made.
  Future<void> setSent(
    String name,
    int size, {
    required DateTime now,
    String? changes,
  }) async {
    await setValue(SyncValue.verified, name);
    await SyncStore.writeFile(
      _txn,
      SyncFile(name, FileState.mine, size: size, day: await _countDay(now)),
    );
    for (final file in (await SyncStore.readFiles(_txn)).values) {
      if (file.isNew) {
        await SyncStore.writeFile(_txn, file.copyWith(isNew: false));
      }
    }
    if (values[SyncValue.changes] == changes) {
      await setValue(SyncValue.unsent, null);
    }
  }

  /// Takes the content of a file into the book and remembers it, with the
  /// [older] ones that need not be read.
  ///
  /// The last file of a phone holds all of the earlier ones, so the others read
  /// only that. If an earlier one has something new, two phones wrote under one
  /// id, or one was set back. Then this phone has to pass it on.
  Future<void> takeFile(
    String name,
    int size,
    Book parts, {
    String? phone,
    BookLock? lock,
    List<String> older = const [],
    bool isLatest = true,
    bool isWhole = true,
  }) async {
    final (:isChanged, :isLost) = await take(parts);
    await takeLock(lock);
    if (phone != null && isLatest) await _namePhone(name, phone);
    if (isLost) await _keepLast();
    if (isChanged && !isLatest) await setValue(SyncValue.unsent, 1);
    await SyncStore.writeFile(
      _txn,
      SyncFile(
        name,
        isWhole ? FileState.seen : FileState.partly,
        size: size,
        isNew: isChanged,
        day: _day,
      ),
    );
    for (final name in older) {
      await SyncStore.writeFile(
        _txn,
        SyncFile(name, FileState.seen, day: _day),
      );
    }
  }

  Future<void> _namePhone(String file, String phone) async {
    final phones = SyncStore.phonesIn(values);
    final writer = StateName.parse(file)?.writer;
    if (writer == null || phones[writer] == phone) return;
    await setValue(SyncValue.phones, jsonEncode({...phones, writer: phone}));
  }

  /// The last file of this phone holds a version that is replaced now, though
  /// nobody had seen it.
  Future<void> _keepLast() async {
    final files = await SyncStore.readFiles(_txn);
    final last = files[values[SyncValue.verified]];
    if (last == null) return;
    await SyncStore.writeFile(_txn, last.copyWith(holdsLost: true));
  }

  /// Takes what is later in [other] into the book, not into the tables. It is
  /// lost if a version of this phone was replaced that nobody had seen.
  Future<({bool isChanged, bool isLost})> take(Book other) async {
    final (:changes, :lost) = join(book, other, own: ownWriters);
    await _put(changes);
    if (changes.isNotEmpty) await setValue(SyncValue.toShow, 1);
    return (isChanged: changes.isNotEmpty, isLost: lost.isNotEmpty);
  }

  /// Makes the tables hold what the book says, or changes nothing and returns
  /// what has to be asked. What the phone has changed must be noted before.
  /// Nothing is asked about what is gone and [replaced] by something else.
  Future<ShowResult> show({
    required DateTime now,
    required String Function() newId,
    BrakeQuestion? asked,
    BrakeAnswer? answer,
    Set<String> replaced = const {},
  }) async {
    var writes = ShowWrites(ShowTarget(book, phone), newId: newId);
    final (:question, :isAnswered) = await _askFor(
      BrakeSide.elsewhere,
      Amounts(phone: phone, other: writes.target.parts, isPhoneLater: false)
        ..drops.removeWhere(
          (key, drop) => drop.after == null && replaced.contains(key),
        ),
      plansNow: plansIn(writes.target.parts.keys),
      now: now,
      asked: asked,
    );
    if (question != null) {
      if (!isAnswered) {
        return (question: question, gone: const <String>{}, isChanged: false);
      }
      if (answer == BrakeAnswer.keep) {
        await _revive(question.lost.keys, now);
        writes = ShowWrites(ShowTarget(book, phone), newId: newId);
      }
    }
    final gone = {...writes.gone};
    if (!writes.isEmpty) {
      await writes.run(_txn);
      phone = await _readPhone(_txn);
    }
    _check(writes.target);
    await _writeShown({
      ...phone.parts,
      for (final MapEntry(:key, value: part) in book.entries)
        if (kindOf(key) == orderKind) key: ?part.value,
    });
    await setValue(SyncValue.toShow, null);
    return (question: null, gone: gone, isChanged: !writes.isEmpty);
  }

  /// Brings back what was deleted or emptied elsewhere, for all phones.
  Future<void> _revive(Iterable<String> things, DateTime now) {
    final stamp = _nextStamp(now);
    return _write({
      for (final thing in things)
        for (final key in _keysOf(thing))
          if (!_isInBook(key))
            key: Part(stamp, phone.parts[key], over: book[key]?.stamp),
    });
  }

  Iterable<String> _keysOf(String thing) => kindOf(thing) == weightTable.kind
      ? [thing]
      : [lifeOf(thing), ...phone.entriesOf(thing)];

  bool _isInBook(String key) =>
      knownOf(key, book[key]?.value) == phone.parts[key];

  void _check(ShowTarget target) {
    final keys = {
      for (final key in {...target.parts.keys, ...phone.parts.keys})
        if (target.parts[key] != phone.parts[key]) kindOf(key),
      for (final MapEntry(key: list, value: ids) in target.orders.entries)
        if (phone.orders[list]?.join('/') != ids.join('/')) orderKind,
    };
    if (keys.isNotEmpty) throw NotShown(keys);
  }
}

/// What [PhoneBook.show] did: the question that has to be answered first, or
/// the keys that are gone from the tables.
// policy: allow-public-api the result of a showing.
typedef ShowResult = ({
  BrakeQuestion? question,
  Set<String> gone,
  bool isChanged,
});
