import 'package:sqflite/sqflite.dart';

import '../merge/merge_rows.dart';
import 'book_lock.dart';
import 'envelope.dart';
import 'file_name.dart';
import 'phone_book.dart';
import 'place.dart';
import 'state_file.dart';
import 'sync_engine.dart';
import 'sync_pictures.dart';
import 'sync_schema.dart';
import 'sync_store.dart';

/// What a phone had at some time. [phone] is null as long as this phone has read
/// nothing of it. With [isBeforeJoin] it is what the phone had before it joined
/// the others.
// policy: allow-public-api a line in the list of earlier days.
typedef EarlierDay = ({
  String file,
  DateTime savedAt,
  String? phone,
  bool isBeforeJoin,
});

/// Looks at what is in the place of the past. Nothing is changed by that: a
/// chosen day becomes a backup, and the person goes on as with a picked one.
// policy: allow-public-api the list of the page.
final class EarlierDays {
  EarlierDays(this._place, this._around);

  final Place _place;
  final SyncSurroundings _around;

  /// All that is there, the latest first by the clocks of the phones.
  Future<List<EarlierDay>> list() async {
    final values = await SyncStore.readValues(await _around.database());
    final phones = {
      ...SyncStore.phonesIn(values),
      for (final own in {...?values[SyncValue.writers]?.split(',')})
        own: _around.phone,
    };
    final names = {
      for (final (:name, size: _) in await _place.list())
        for (final kind in FileKind.values)
          if (StateName.parse(name, kind: kind) case final parsed?
              when parsed.book == values[SyncValue.book])
            name: parsed,
    };
    return [
      for (final name
          in names.values.toList()..sort((a, b) => b.time.compareTo(a.time)))
        (
          file: name.text,
          savedAt: name.savedAt,
          phone: phones[name.writer],
          isBeforeJoin: name.kind == FileKind.before,
        ),
    ];
  }

  /// Makes the copy of the data of this phone at [path] one of [day]. What is
  /// only for this phone stays as it is today. Throws a [BadFile], a
  /// [TooNewFile] or a [PlaceError]. The copy is of no use then.
  Future<void> write(EarlierDay day, String path, {BookSeal? seal}) async {
    final bytes = await _place.read(day.file);
    final state = StateFile.decode(day.file, bytes, seal: seal);
    if (state.skipped > 0) throw const TooNewFile();
    final db = await openDatabase(path, singleInstance: false);
    final Set<String> pictures;
    try {
      await db.transaction((txn) => _fill(txn, state));
      pictures = await SyncPictures.shownIn(db);
    } finally {
      await db.close();
    }
    try {
      final listed = <String, Set<int?>>{};
      for (final (:name, :size) in await _place.list()) {
        (listed[name] ??= {}).add(size);
      }
      // They only lie there until a row shows them.
      await SyncPictures(
        _place,
        _around,
        () async {},
      ).sync(listed, book: state.book, seal: seal, only: pictures);
    } on PlaceError {
      // Without them the day is still worth looking at.
    }
  }

  Future<void> _fill(Transaction txn, PhoneState state) async {
    await SyncStore.drop(txn);
    for (final table in [
      for (final table in mergedTables.keys)
        if (table != exerciseTable.table) table,
      'PlanDraft',
    ]) {
      await txn.delete(table);
    }
    await txn.delete(exerciseTable.table, where: 'isCustom = 1');
    await SyncStore.create(txn);
    await SyncStore.writeBook(txn, state.parts);
    // Nobody has to be asked: there is nothing left that could be deleted.
    await (await PhoneBook.open(
      txn,
    )).show(now: _around.now(), newId: _around.newId);
    await SyncStore.drop(txn);
  }
}
