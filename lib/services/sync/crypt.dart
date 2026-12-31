import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show Hmac, sha256;
import 'package:cryptography/cryptography.dart'
    show Mac, SecretBoxAuthenticationError, SecretKeyData;
import 'package:cryptography/dart.dart' show DartArgon2id, DartXchacha20;

/// The phone could not do it, most likely for want of memory.
// policy: allow-public-api it can work a moment later.
final class CryptFailed implements Exception {
  const CryptFailed();
}

/// Everything that needs a library for cryptography. No other file knows it, so
/// another one could take its place: both parts are published standards,
/// XChaCha20-Poly1305 and Argon2id, and the tests hold it to their examples.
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

  final _random = Random.secure();

  Uint8List random(int length) =>
      Uint8List.fromList(List.generate(length, (_) => _random.nextInt(256)));

  /// Locks [content] with [key]. Only who has both the key and [bound] can open
  /// it. A new random nonce is in front, long enough to never come twice.
  Uint8List seal(Uint8List key, Uint8List content, Uint8List bound) {
    final nonce = random(_nonceBytes);
    final state = const DartXchacha20.poly1305Aead().newState()
      ..initializeSync(
        isEncrypting: true,
        secretKey: SecretKeyData(key),
        nonce: nonce,
        aad: bound,
      );
    // It writes over what it is given.
    final locked = state.convertSync(Uint8List.fromList(content));
    return Uint8List(content.length + sealBytes)
      ..setAll(0, nonce)
      ..setAll(_nonceBytes, locked)
      ..setAll(_nonceBytes + content.length, state.mac.bytes);
  }

  /// Null if it was locked with another key or [bound], or was changed since.
  Uint8List? open(Uint8List key, Uint8List sealed, Uint8List bound) {
    if (sealed.length < sealBytes) return null;
    final end = sealed.length - _tagBytes;
    final state = const DartXchacha20.poly1305Aead().newState()
      ..initializeSync(
        isEncrypting: false,
        secretKey: SecretKeyData(key),
        nonce: Uint8List.sublistView(sealed, 0, _nonceBytes),
        aad: bound,
      );
    try {
      return Uint8List.fromList(
        state.convertSync(
          sealed.sublist(_nonceBytes, end),
          expectedMac: Mac(sealed.sublist(end)),
        ),
      );
    } on SecretBoxAuthenticationError {
      return null;
    }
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
  ) async {
    try {
      return await Isolate.run(() async {
        final way = DartArgon2id(
          parallelism: 1,
          memory: memory,
          iterations: rounds,
          hashLength: length,
          // This one is enough.
          maxIsolates: 0,
        );
        final key = await way.deriveKey(
          secretKey: SecretKeyData(password),
          nonce: salt,
        );
        return Uint8List.fromList(await key.extractBytes());
      });
    } on OutOfMemoryError {
      throw const CryptFailed();
    }
  }
}
