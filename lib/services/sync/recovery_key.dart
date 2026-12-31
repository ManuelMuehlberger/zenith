import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'crypt.dart';

/// The second way to open the data, if the password is lost: 152 random bits
/// to write down, shown once. It is not kept on the phone.
// policy: allow-public-api what a person writes down.
final class RecoveryKey {
  RecoveryKey._(this._bytes);

  factory RecoveryKey.random(Crypt crypt) => RecoveryKey._(crypt.random(_size));

  /// What a person typed, or null if a letter is wrong.
  // policy: allow-public-api typed on a new phone.
  static RecoveryKey? parse(String typed) {
    final text = typed
        .toUpperCase()
        .replaceAll(RegExp(r'[\s-]'), '')
        .replaceAll('O', '0')
        .replaceAll(RegExp('[IL]'), '1');
    if (text.length != _letters) return null;
    var bits = BigInt.zero;
    for (final letter in text.split('')) {
      final value = _alphabet.indexOf(letter);
      if (value < 0) return null;
      bits = bits << 5 | BigInt.from(value);
    }
    final all = [
      for (var i = _size; i >= 0; i--)
        (bits >> 8 * i & BigInt.from(255)).toInt(),
    ];
    final key = RecoveryKey._(Uint8List.fromList(all.sublist(0, _size)));
    return key._check == all.last ? key : null;
  }

  static const _size = 19;
  static const _letters = 32;

  /// Without letters that look like others.
  static const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  final Uint8List _bytes;

  int get _check => sha256.convert(_bytes).bytes.first;

  /// Long enough to need no stretching.
  Uint8List get key => Uint8List.fromList(
    sha256.convert([...utf8.encode('zenith recovery '), ..._bytes]).bytes,
  );

  /// Eight groups of four.
  String get text {
    var bits = BigInt.zero;
    for (final byte in [..._bytes, _check]) {
      bits = bits << 8 | BigInt.from(byte);
    }
    final letters = [
      for (var i = _letters - 1; i >= 0; i--)
        _alphabet[(bits >> 5 * i & BigInt.from(31)).toInt()],
    ];
    return [
      for (var i = 0; i < _letters; i += 4) letters.sublist(i, i + 4).join(),
    ].join('-');
  }
}
