import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/envelope.dart';

/// What a password adds is in book_lock_test.dart.
void main() {
  final content = Uint8List.fromList([0, 10, 255]);
  final bytes = Envelope.close('name', content, kind: 'picture', book: 'book');
  Uint8List open(Uint8List bytes, {String name = 'name', String? kind}) =>
      Envelope.open(
        name,
        bytes,
        kind: kind ?? 'picture',
        mostBytes: 1000,
      ).content;

  test('gives the content back, whatever is in it', () {
    expect(open(bytes), content);
    expect(
      utf8.decode(bytes, allowMalformed: true),
      startsWith('{"zenith":"picture","format":1,"needs":1,"book":"book"}\n'),
    );
  });

  test('a file is only taken for what it says, under its own name', () {
    final isBad = throwsA(isA<BadFile>());
    expect(() => open(bytes, kind: 'state'), isBad);
    expect(() => open(bytes, name: 'other'), isBad);
    expect(() => open(Uint8List(0)), isBad);
    expect(() => open(Uint8List(1001)), isBad);
    for (var at = 0; at < bytes.length; at++) {
      final changed = Uint8List.fromList(bytes)..[at] ^= 1;
      expect(() => open(changed), isBad, reason: 'byte $at');
      expect(() => open(Uint8List.sublistView(bytes, 0, at)), isBad);
    }
  });

  test('one for a later version is told apart', () {
    final later = Envelope.close(
      'name',
      content,
      kind: 'picture',
      book: 'book',
      needs: Envelope.format + 1,
    );
    expect(() => open(later), throwsA(isA<TooNewFile>()));
  });
}
