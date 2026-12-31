import 'dart:convert';
import 'dart:typed_data';

import 'crypt.dart';
import 'recovery_key.dart';
import 'stamp.dart';

/// How a password is made hard to guess.
// policy: allow-public-api lower in the tests, higher in some years.
final class Hardness {
  const Hardness({this.memory = 64 * 1024, this.rounds = 3});

  /// In KiB.
  final int memory;
  final int rounds;

  /// More would use up a phone, and is not from this app.
  bool get isBearable =>
      memory >= 8 && memory <= 256 * 1024 && rounds >= 1 && rounds <= 10;
}

/// The key that opens all files, itself locked twice: with the password, and
/// with the recovery key. It stands open in every file, so that any single one
/// can be opened without the others.
// policy: allow-public-api the head of every file.
final class BookLock {
  const BookLock._({
    required this.stamp,
    required this.salt,
    required this.hardness,
    required this.byPassword,
    required this.byRecovery,
  });

  /// The latest lock of a book counts, wherever the password was changed.
  final String stamp;
  final Uint8List salt;
  final Hardness hardness;
  final Uint8List byPassword;
  final Uint8List byRecovery;

  /// Locks [key], the key of [book].
  static Future<BookLock> make(
    Crypt crypt, {
    required String book,
    required Uint8List key,
    required String password,
    required RecoveryKey recovery,
    required DateTime now,
    Hardness hardness = const Hardness(),
  }) async {
    final salt = crypt.random(Crypt.saltBytes);
    return BookLock._(
      // No phone has an id yet. A later lock is that of a phone.
      stamp: Stamp.next(now: now, writer: book),
      salt: salt,
      hardness: hardness,
      byPassword: await _stretch(
        crypt,
        password,
        salt,
        hardness,
        (made) => crypt.seal(made, key, _bound(book, 'password')),
      ),
      byRecovery: crypt.seal(recovery.key, key, _bound(book, 'recovery')),
    );
  }

  /// Calls [use] with the key made of [password], which is wiped after it.
  static Future<T> _stretch<T>(
    Crypt crypt,
    String password,
    Uint8List salt,
    Hardness hardness,
    T Function(Uint8List made) use,
  ) async {
    final typed = utf8.encode(password);
    Uint8List? made;
    try {
      made = await crypt.stretch(
        typed,
        salt,
        memory: hardness.memory,
        rounds: hardness.rounds,
      );
      return use(made);
    } finally {
      typed.fillRange(0, typed.length, 0);
      made?.fillRange(0, made.length, 0);
    }
  }

  /// So that a lock of another book, or the other half of this one, does not
  /// fit.
  static Uint8List _bound(String book, String way) =>
      utf8.encode('zenith lock $book $way');

  /// The same key behind a new password. The recovery key stays as it is.
  // policy: allow-public-api a person can change the password.
  Future<BookLock> withPassword(
    Crypt crypt, {
    required String book,
    required Uint8List key,
    required String password,
    Hardness hardness = const Hardness(),
  }) async {
    final salt = crypt.random(Crypt.saltBytes);
    return BookLock._(
      stamp: stamp,
      salt: salt,
      hardness: hardness,
      byPassword: await _stretch(
        crypt,
        password,
        salt,
        hardness,
        (made) => crypt.seal(made, key, _bound(book, 'password')),
      ),
      byRecovery: byRecovery,
    );
  }

  BookLock withStamp(String stamp) => BookLock._(
    stamp: stamp,
    salt: salt,
    hardness: hardness,
    byPassword: byPassword,
    byRecovery: byRecovery,
  );

  /// The key of [book], or null if the password is another one.
  Future<Uint8List?> openWithPassword(
    Crypt crypt,
    String book,
    String password,
  ) => _stretch(
    crypt,
    password,
    salt,
    hardness,
    (made) => crypt.open(made, byPassword, _bound(book, 'password')),
  );

  /// The key of [book], or null if [recovery] is that of another one.
  Uint8List? openWithRecovery(Crypt crypt, String book, RecoveryKey recovery) =>
      crypt.open(recovery.key, byRecovery, _bound(book, 'recovery'));

  Map<String, Object> toJson() => {
    'stamp': stamp,
    'way': 'argon2id',
    'memory': hardness.memory,
    'rounds': hardness.rounds,
    'salt': base64Encode(salt),
    'password': base64Encode(byPassword),
    'recovery': base64Encode(byRecovery),
  };

  /// Throws a [FormatException] if it is none, or one that this phone cannot
  /// bear.
  static BookLock parse(Object? json) {
    const bad = FormatException('lock');
    if (json case {
      'stamp': final String stamp,
      'way': 'argon2id',
      'memory': final int memory,
      'rounds': final int rounds,
      'salt': final String salt,
      'password': final String password,
      'recovery': final String recovery,
    } when Stamp.isValid(stamp)) {
      final hardness = Hardness(memory: memory, rounds: rounds);
      if (!hardness.isBearable) throw bad;
      return BookLock._(
        stamp: stamp,
        salt: _bytes(salt, Crypt.saltBytes),
        hardness: hardness,
        byPassword: _bytes(password, Crypt.keyBytes + Crypt.sealBytes),
        byRecovery: _bytes(recovery, Crypt.keyBytes + Crypt.sealBytes),
      );
    }
    throw bad;
  }

  static Uint8List _bytes(String text, int length) {
    final bytes = base64Decode(text);
    if (bytes.length != length) throw const FormatException('lock');
    return bytes;
  }
}

/// What a phone needs to read and write the files of a book with a password.
// policy: allow-public-api given to every file.
final class BookSeal {
  const BookSeal(this._crypt, this._key, this.lock);

  final Crypt _crypt;
  final Uint8List _key;
  final BookLock lock;

  BookSeal withLock(BookLock lock) => BookSeal(_crypt, _key, lock);

  Uint8List close(Uint8List content, Uint8List bound) =>
      _crypt.seal(_key, content, bound);

  /// Says nothing about [text] to whoever has no key, and is the same on every
  /// phone that has it.
  String nameOf(String text) => _crypt.nameOf(_key, text);

  /// Null if it is not from this book or was changed.
  Uint8List? open(Uint8List sealed, Uint8List bound) =>
      _crypt.open(_key, sealed, bound);
}
