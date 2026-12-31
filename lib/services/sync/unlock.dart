import 'dart:typed_data';

import 'book_lock.dart';
import 'crypt.dart';
import 'file_name.dart';
import 'place.dart';
import 'state_file.dart';

/// Why the data in a place could not be opened.
// policy: allow-public-api what the page says when a phone joins.
enum UnlockProblem {
  /// There is no file of this book.
  nothing,

  /// The files are there, but none is whole.
  damaged,

  /// None of the locks opens with it.
  wrong,

  /// Written by an app that is too new for this one.
  tooNew,

  /// The phone has not enough memory free.
  memory,
}

/// Finds the key of [book] with the password or the recovery key alone. Any
/// single whole file is enough. The newest is tried first, but its phone may
/// not know a new password yet, or it may be damaged, so others follow.
// policy: allow-public-api the first step of a phone that joins.
Future<({Uint8List? key, BookLock? lock, UnlockProblem? problem})> unlockBook(
  Place place, {
  required String book,
  required Crypt crypt,
  required Future<Uint8List?> Function(BookLock lock) open,
}) async {
  var problem = UnlockProblem.nothing;
  // Opening a lock takes long, and most files have the same.
  final keys = <String, Uint8List?>{};
  var locks = 0;
  for (final name in _newestFirst(await place.list(), book).take(_mostFiles)) {
    if (locks >= _mostLocks) break;
    try {
      final bytes = await place.read(name);
      final lock = StateFile.readLock(name, bytes);
      locks++;
      final text = '${lock.toJson()}';
      if (!keys.containsKey(text)) keys[text] = await open(lock);
      final key = keys[text];
      if (key == null) {
        problem = UnlockProblem.wrong;
        continue;
      }
      StateFile.decode(name, bytes, seal: BookSeal(crypt, key, lock));
      return (key: key, lock: lock, problem: null);
    } on PlaceError catch (error) {
      if (error.problem != PlaceProblem.gone) rethrow;
    } on BadFile {
      if (problem != UnlockProblem.wrong) problem = UnlockProblem.damaged;
    } on TooNewFile {
      if (problem != UnlockProblem.wrong) problem = UnlockProblem.tooNew;
    } on CryptFailed {
      return (key: null, lock: null, problem: UnlockProblem.memory);
    }
  }
  return (key: null, lock: null, problem: problem);
}

/// An untrusted place can have a thousand of them.
const _mostFiles = 100;
const _mostLocks = 8;

/// The last file of every phone, and then the others.
List<String> _newestFirst(List<PlaceFile> listed, String book) {
  final names = {
    for (final (:name, size: _) in listed)
      if (StateName.parse(name) case final parsed? when parsed.book == book)
        name: parsed,
  }.values.toList()..sort((a, b) => b.time.compareTo(a.time));
  final writers = <String>{};
  final last = [
    for (final name in names)
      if (writers.add(name.writer)) name,
  ];
  return [
    for (final name in {...last, ...names}) name.text,
  ];
}
