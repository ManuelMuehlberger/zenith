import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/crypt.dart';

Uint8List _hex(String text) {
  final digits = text.replaceAll(RegExp(r'\s'), '');
  return Uint8List.fromList([
    for (var i = 0; i < digits.length; i += 2)
      int.parse(digits.substring(i, i + 2), radix: 16),
  ]);
}

void main() {
  late Crypt crypt;
  setUpAll(() async => crypt = Crypt());

  final key = _hex(
    '808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9f',
  );
  final bound = _hex('50515253c0c1c2c3c4c5c6c7');

  test('opens the published example of XChaCha20-Poly1305', () {
    // draft-irtf-cfrg-xchacha-03, A.3.1. libsodium has the same one.
    final sealed = _hex(
      '404142434445464748494a4b4c4d4e4f5051525354555657'
      'bd6d179d3e83d43b9576579493c0e939572a1700252bfaccbed2902c21396cbb'
      '731c7f1b0b4aa6440bf3a82f4eda7e39ae64c6708c54c216cb96b72e1213b452'
      '2f8c9ba40db5d945b11b69b982c1bb9e3f3fac2bc369488f76b2383565d3fff9'
      '21f9664c97637da9768812f615c68b13b52e'
      'c0875924c1c7987947deafd8780acf49',
    );
    expect(
      utf8.decode(crypt.open(key, sealed, bound)!),
      "Ladies and Gentlemen of the class of '99: If I could offer you only one "
      'tip for the future, sunscreen would be it.',
    );
  });

  test('makes the published keys of Argon2id', () async {
    // Two of the examples in the tests of libsodium, pwhash_argon2id.c.
    for (final (:password, :salt, :rounds, :memory, :expected) in const [
      (
        password:
            '4a857e2ee8aa9b6056f2424e84d24a72473378906ee04a46cb05311502d5250b'
            '82ad86b83c8f20a23dbb74f6da60b0b6ecffd67134d45946ac8ebfb3064294bc'
            '097d43ced68642bfb8bbbdd0f50b30118f5e',
        salt:
            '39d82eef32010b8b79cc5ba88ed539fbaba741100f2edbeca7cc171ffeabf258',
        rounds: 3,
        memory: 1432947 ~/ 1024,
        expected:
            '08d8cd330c57e1b4643241d05bb468ba4ee4e932cd0858816be9ef15360b27bb'
            'd06a87130ee92222be267a29b81f5ae8fe8613324cfc4832dc49387fd0602f1c'
            '57b4d0f3855db94fb7e12eb05f9a484aed4a4307abf586cd3d55c809bc081541'
            'e00b682772fb2066504ff935b8ebc551a2083882f874bc0fae68e56848ae34c9'
            '1097c3bf0cca8e75c0797eef3efde3f75e005815018db3cf7c109a812264c4de'
            '69dcb22322dbbcfa447f5b00ecd1b04a7be1569c8e556adb7bba48adf81d',
      ),
      (
        password:
            'b540beb016a5366524d4605156493f9874514a5aa58818cd0c6dfffaa9e90205'
            'f17b',
        salt:
            '44071f6d181561670bda728d43fb79b443bb805afdebaf98622b5165e01b15fb',
        rounds: 1,
        memory: 1631659 ~/ 1024,
        expected:
            '7fb72409b0987f8190c3729710e98c3f80c5a8727d425fdcde7f3644d467fe97'
            '3f5b5fee683bd3fce812cb9ae5e9921a2d06c2f1905e4e839692f2b934b682f1'
            '1a2fe2b90482ea5dd234863516dba6f52dc0702d324ec77d860c2e181f84472b'
            'd7104fedce071ffa93c5309494ad51623d214447a7b2b1462dc7d5d55a1f6fd5'
            'b54ce024118d86f0c6489d16545aaa87b6689dad9f2fb47fda9894f8e12b87d9'
            '78b483ccd4cc5fd9595cdc7a818452f915ce2f7df95ec12b1c72e3788d473441'
            'd884f9748eb14703c21b45d82fd667b85f5b2d98c13303b3fe76285531a826b6'
            'fc0fe8e3dddecf',
      ),
    ]) {
      final made = await crypt.stretch(
        _hex(password),
        // Only as much as it reads.
        _hex(salt.substring(0, 32)),
        memory: memory,
        rounds: rounds,
        length: expected.length ~/ 2,
      );
      expect(made, _hex(expected));
    }
  });

  test('gives back what was locked, whatever its length', () {
    for (final length in [0, 1, 15, 16, 17, 63, 64, 65, 100000]) {
      final content = crypt.random(length);
      final sealed = crypt.seal(key, content, bound);
      expect(sealed, hasLength(length + Crypt.sealBytes));
      expect(crypt.open(key, sealed, bound), content);
    }
  });

  test('opens nothing that was changed, cut or bound to something else', () {
    final content = Uint8List.fromList(List.generate(100, (i) => i));
    final sealed = crypt.seal(key, content, bound);
    for (var at = 0; at < sealed.length; at++) {
      for (final change in [1, 0x80]) {
        final other = Uint8List.fromList(sealed)..[at] ^= change;
        expect(crypt.open(key, other, bound), isNull, reason: '$at');
      }
      expect(crypt.open(key, sealed.sublist(0, at), bound), isNull);
    }
    for (var at = 0; at < key.length; at++) {
      final other = Uint8List.fromList(key)..[at] ^= 1;
      expect(crypt.open(other, sealed, bound), isNull, reason: '$at');
    }
    for (final other in [Uint8List(0), bound.sublist(1), key]) {
      expect(crypt.open(key, sealed, other), isNull);
    }
  });

  test('fails if the phone cannot do it, and is not taken for a wrong '
      'password', () {
    expect(
      // More than Argon2id knows, so that no phone tries.
      crypt.stretch(key, Uint8List(16), memory: 1 << 33, rounds: 1),
      throwsA(isA<CryptFailed>()),
    );
  });

  test('takes no key or salt of another length', () {
    // The library would read what is behind it.
    for (final length in [0, 31, 33]) {
      final other = Uint8List(length);
      expect(() => crypt.seal(other, key, bound), throwsArgumentError);
      expect(
        () => crypt.open(other, Uint8List(99), bound),
        throwsArgumentError,
      );
    }
    expect(
      crypt.stretch(key, Uint8List(15), memory: 8, rounds: 1),
      throwsArgumentError,
    );
  });

  test('works in an isolate of its own, many at once', () async {
    final content = crypt.random(3 << 20);
    final opened = await Future.wait([
      for (var i = 0; i < 8; i++)
        Isolate.run(() {
          final sealed = Crypt().seal(key, content, bound);
          return Crypt().open(key, sealed, bound);
        }),
    ]);
    for (final one in opened) {
      expect(sha256.convert(one!), sha256.convert(content));
    }
  });

  test('never uses a nonce twice, and random is not the same', () {
    final nonces = <String>{};
    for (var i = 0; i < 20000; i++) {
      final sealed = crypt.seal(key, Uint8List(1), bound);
      nonces.add(base64Encode(sealed.sublist(0, 24)));
    }
    expect(nonces, hasLength(20000));
    // Not a counter, which a phone that was set back would repeat.
    expect({for (final nonce in nonces) nonce[0]}, hasLength(64));
    expect({
      for (var i = 0; i < 1000; i++) base64Encode(crypt.random(16)),
    }, hasLength(1000));
  });

  test('names stay the same for years, and need the key', () {
    // Worked out with another program. If it changes, every picture is sent
    // again.
    expect(
      crypt.nameOf(key, 'cover_1.jpg'),
      'f666ba950acb62e34de24d734fb0fed313f06cbe2e9d9d65c98fcd4027fdc2cb',
    );
    expect(
      crypt.nameOf(Uint8List(32), 'cover_1.jpg'),
      isNot(contains('f666ba')),
    );
  });
}
