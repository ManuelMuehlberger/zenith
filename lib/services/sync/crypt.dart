import 'dart:convert';
import 'dart:ffi';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show Hmac, sha256;
import 'package:sodium/sodium.ffi.dart' show LibSodiumFFI, SodiumPointer;

/// The phone could not do it, most likely for want of memory.
// policy: allow-public-api it can work a moment later.
final class CryptFailed implements Exception {
  const CryptFailed();
}

/// Everything that needs a library for cryptography. No other file knows it, so
/// another one could take its place: both parts are published standards,
/// XChaCha20-Poly1305 and Argon2id, and the tests hold it to their examples.
///
/// It is libsodium, built from its source together with the app. It is called
/// without the classes that the package puts around it for the same: those do
/// not notice when there is no memory left.
// policy: allow-public-api the one way to the library.
final class Crypt {
  Crypt();

  static const keyBytes = 32;
  static const saltBytes = 16;
  static const _nonceBytes = 24;
  static const _tagBytes = 16;

  /// What [seal] adds to the content.
  // policy: allow-public-api the length of a locked key is known.
  static const sealBytes = _nonceBytes + _tagBytes;

  /// Every isolate has its own. To start it again does nothing.
  static final _sodium = _started();

  static LibSodiumFFI _started() {
    const sodium = LibSodiumFFI();
    if (sodium.sodium_init() < 0) throw const CryptFailed();
    return sodium;
  }

  /// Runs [use] with the [parts] one after the other in memory of libsodium.
  /// It is not written to the disk where the phone allows that, and is wiped
  /// at the end. Nothing of it may be kept.
  static T _within<T>(
    List<Uint8List> parts,
    T Function(Pointer<UnsignedChar> start, Uint8List all) use,
  ) {
    final length = parts.fold(0, (sum, part) => sum + part.length);
    final memory = _sodium.sodium_malloc(length);
    if (memory == nullptr) throw const CryptFailed();
    // Also wipes it if the isolate is ended in the middle.
    final kept = SodiumPointer<Uint8>.raw(_sodium, memory.cast(), length);
    try {
      final all = memory.cast<Uint8>().asTypedList(length);
      var at = 0;
      for (final part in parts) {
        all.setAll(at, part);
        at += part.length;
      }
      return use(memory.cast(), all);
    } finally {
      kept.dispose();
    }
  }

  Uint8List random(int length) => _within([Uint8List(length)], (start, all) {
    _sodium.randombytes_buf(start.cast(), length);
    return Uint8List.fromList(all);
  });

  /// Locks [content] with [key]. Only who has both the key and [bound] can open
  /// it. A new random nonce is in front, long enough to never come twice.
  Uint8List seal(Uint8List key, Uint8List content, Uint8List bound) {
    _check(key, keyBytes);
    final nonce = random(_nonceBytes);
    final end = content.length + sealBytes;
    return _within([nonce, content, Uint8List(_tagBytes), key, bound], (
      start,
      all,
    ) {
      final failed = _sodium.crypto_aead_xchacha20poly1305_ietf_encrypt(
        start + _nonceBytes,
        nullptr,
        start + _nonceBytes,
        content.length,
        start + (end + keyBytes),
        bound.length,
        nullptr,
        start,
        start + end,
      );
      if (failed != 0) throw const CryptFailed();
      return Uint8List.fromList(Uint8List.sublistView(all, 0, end));
    });
  }

  /// Null if it was locked with another key or [bound], or was changed since.
  Uint8List? open(Uint8List key, Uint8List sealed, Uint8List bound) {
    _check(key, keyBytes);
    if (sealed.length < sealBytes) return null;
    final end = sealed.length;
    return _within([sealed, key, bound], (start, all) {
      final failed = _sodium.crypto_aead_xchacha20poly1305_ietf_decrypt(
        start + _nonceBytes,
        nullptr,
        nullptr,
        start + _nonceBytes,
        end - _nonceBytes,
        start + (end + keyBytes),
        bound.length,
        start,
        start + end,
      );
      if (failed != 0) return null;
      return Uint8List.fromList(
        Uint8List.sublistView(all, _nonceBytes, end - _tagBytes),
      );
    });
  }

  /// The library reads as much as it needs, whatever is there.
  static void _check(Uint8List bytes, int length) {
    if (bytes.length == length) return;
    throw ArgumentError.value(bytes.length, 'length', 'not $length');
  }

  /// A name for [text] that only who has [key] can make or check.
  String nameOf(Uint8List key, String text) {
    // Another key, as this one already locks the files.
    final own = Hmac(sha256, key).convert(utf8.encode('zenith names')).bytes;
    return '${Hmac(sha256, own).convert(utf8.encode(text))}';
  }

  /// Makes a key of a password with Argon2id. It takes [memory] KiB and long,
  /// so that nobody can try many. That is done beside the app.
  Future<Uint8List> stretch(
    Uint8List password,
    Uint8List salt, {
    required int memory,
    required int rounds,
    int length = keyBytes,
  }) => _stretch(password, salt, memory, rounds, length);

  /// Has nothing of this class, as all that is near is copied.
  static Future<Uint8List> _stretch(
    Uint8List password,
    Uint8List salt,
    int memory,
    int rounds,
    int length,
  ) => Isolate.run(() {
    _check(salt, saltBytes);
    return _within([Uint8List(length), salt, password], (start, all) {
      final failed = _sodium.crypto_pwhash(
        start,
        length,
        (start + (length + saltBytes)).cast(),
        password.length,
        start + length,
        rounds,
        memory * 1024,
        _sodium.crypto_pwhash_alg_argon2id13(),
      );
      // The copy that came to this isolate.
      password.fillRange(0, password.length, 0);
      if (failed != 0) throw const CryptFailed();
      return Uint8List.fromList(Uint8List.sublistView(all, 0, length));
    });
  });
}
