import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/crypt.dart';
import 'package:zenith/services/sync/recovery_key.dart';

void main() {
  late Crypt crypt;
  setUpAll(() async => crypt = await Crypt.load());

  test('can be written down and typed again', () {
    for (var i = 0; i < 300; i++) {
      final made = RecoveryKey.random(crypt);
      expect(
        made.text,
        matches(RegExp(r'^([0-9A-HJKMNP-TV-Z]{4}-){7}[0-9A-HJKMNP-TV-Z]{4}$')),
      );
      for (final typed in [
        made.text,
        made.text.toLowerCase(),
        made.text.replaceAll('-', ' '),
        ' ${made.text.replaceAll('-', '')}\n',
        made.text.replaceAll('0', 'o').replaceAll('1', i.isEven ? 'l' : 'I'),
      ]) {
        expect(RecoveryKey.parse(typed)?.key, made.key, reason: typed);
      }
    }
  });

  test('stays the same with every version of the app', () {
    // Made without this code.
    const text = '006H-M9SM-8575-PT3N-GA7S-SADP-RF8D-VTP6';
    final key = RecoveryKey.parse(text)!;
    expect(key.text, text);
    expect(
      [
        for (final byte in key.key) byte.toRadixString(16).padLeft(2, '0'),
      ].join(),
      '76ad9a53ebe01657e6a2f6ab5c0e769e903bb3a4bc072ae0ec1dfd61185a23c3',
    );
  });

  test('is 32 bytes, and another one each time', () {
    final keys = [for (var i = 0; i < 100; i++) RecoveryKey.random(crypt)];
    expect(keys.first.key, hasLength(Crypt.keyBytes));
    expect({for (final key in keys) '${key.key}'}, hasLength(100));
  });

  test('tells most mistakes at once', () {
    final made = RecoveryKey.random(crypt).text;
    var missed = 0;
    for (var at = 0; at < made.length; at++) {
      if (made[at] == '-') continue;
      for (final letter in '0123456789ABCDEFGHJKMNPQRSTVWXYZ'.split('')) {
        if (letter == made[at]) continue;
        final typed = made.replaceRange(at, at + 1, letter);
        if (RecoveryKey.parse(typed) != null) missed++;
      }
    }
    // One in 256 of 992, by chance.
    expect(missed, lessThan(25));
    for (final typed in ['', 'abc', made.substring(1), '${made}0', 'U$made']) {
      expect(RecoveryKey.parse(typed), isNull, reason: typed);
    }
    expect(RecoveryKey.parse(made.replaceRange(0, 1, 'U')), isNull);
    expect(RecoveryKey.parse(made.replaceRange(0, 1, 'ü')), isNull);
  });
}
