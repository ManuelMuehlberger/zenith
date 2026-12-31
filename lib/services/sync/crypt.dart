import 'dart:typed_data';

import 'package:sodium/sodium_sumo.dart';

/// The phone could not do it, most likely for want of memory.
// policy: allow-public-api it can work a moment later.
final class CryptFailed implements Exception {
  const CryptFailed();
}

/// Everything that needs a library for cryptography, which is libsodium. No
/// other file knows it, so another one could take its place: both parts are
/// published standards, XChaCha20-Poly1305 and Argon2id.
// policy: allow-public-api the one way to the library.
final class Crypt {
  Crypt._(this._sodium);

  static Future<Crypt> load() async => Crypt._(await SodiumSumoInit.init());

  final SodiumSumo _sodium;

  static const keyBytes = 32;
  static const saltBytes = 16;
  static const _nonceBytes = 24;
  static const _tagBytes = 16;

  /// What [seal] adds to the content.
  // policy: allow-public-api the length of a locked key is known.
  static const sealBytes = _nonceBytes + _tagBytes;

  Uint8List random(int length) => _sodium.randombytes.buf(length);

  /// Locks [content] with [key]. Only who has both the key and [bound] can open
  /// it. A new random nonce is in front, long enough to never come twice.
  Uint8List seal(Uint8List key, Uint8List content, Uint8List bound) {
    final nonce = random(_nonceBytes);
    final secret = _sodium.secureCopy(key);
    try {
      final locked = _sodium.crypto.aeadXChaCha20Poly1305IETF.encrypt(
        message: content,
        nonce: nonce,
        key: secret,
        additionalData: bound,
      );
      return Uint8List(nonce.length + locked.length)
        ..setAll(0, nonce)
        ..setAll(nonce.length, locked);
    } finally {
      secret.dispose();
    }
  }

  /// Null if it was locked with another key or [bound], or was changed since.
  Uint8List? open(Uint8List key, Uint8List sealed, Uint8List bound) {
    if (sealed.length < sealBytes) return null;
    final secret = _sodium.secureCopy(key);
    try {
      return _sodium.crypto.aeadXChaCha20Poly1305IETF.decrypt(
        cipherText: Uint8List.sublistView(sealed, _nonceBytes),
        nonce: Uint8List.sublistView(sealed, 0, _nonceBytes),
        key: secret,
        additionalData: bound,
      );
    } on SodiumException {
      return null;
    } finally {
      secret.dispose();
    }
  }

  /// Makes a key of a password with Argon2id. It takes [memory] KiB and long,
  /// so that nobody can try many. That is done beside the app.
  Future<Uint8List> stretch(
    Uint8List password,
    Uint8List salt, {
    required int memory,
    required int rounds,
    int length = keyBytes,
  }) async {
    final sodium = _sodium;
    try {
      return await sodium.runIsolated(
        _stretching(password, salt, memory, rounds, length),
      );
    } on SodiumException {
      throw const CryptFailed();
    }
  }

  /// Holds nothing but what it needs, as all of it is copied.
  static SodiumIsolateCallback<Uint8List> _stretching(
    Uint8List password,
    Uint8List salt,
    int memory,
    int rounds,
    int length,
  ) => (_, _) async {
    final sodium = await SodiumSumoInit.init();
    final key = sodium.crypto.pwhash.callRaw(
      outLen: length,
      password: Int8List.sublistView(password),
      salt: salt,
      opsLimit: rounds,
      memLimit: memory * 1024,
      alg: CryptoPwhashAlgorithm.argon2id13,
    );
    try {
      return key.extractBytes();
    } finally {
      key.dispose();
    }
  };
}
