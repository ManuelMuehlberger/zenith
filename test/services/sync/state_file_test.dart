import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/envelope.dart';
import 'package:zenith/services/sync/part.dart';
import 'package:zenith/services/sync/state_file.dart';

const _name = 'state.b.w.1.r.zen';
const _stamp = '000000001-0000-aaaaaaaaaaaaaaaa';
const _other = '000000002-0000-bbbbbbbbbbbbbbbb';

PhoneState _state([Book? parts]) => PhoneState(
  book: 'book',
  writer: 'writer',
  phone: 'Phone "1"',
  app: '1.0.0',
  saved: DateTime.utc(2026, 12, 31, 18, 15),
  parts:
      parts ??
      const {
        'plan/a/life': Part(_stamp, 'true'),
        'plan/a/name': Part(_other, '{"name":"Pü\\n\\u2028sh"}', over: _stamp),
        'plan/b/life': Part(_other, null),
        'newer/thing': Part(_other, '{"x":[1,2.5]}'),
      },
);

/// A file with a right checksum around whatever is given.
Uint8List _made(Map<String, Object?> head, List<int> body) {
  final first = utf8.encode(jsonEncode(head));
  final sum = sha256.convert([
    ...utf8.encode(_name),
    10,
    ...first,
    10,
    ...body,
  ]);
  return Uint8List.fromList([
    ...first,
    10,
    ...utf8.encode('$sum'),
    10,
    ...body,
  ]);
}

const _head = {'zenith': 'state', 'format': 1, 'needs': 1, 'book': 'book'};
List<int> _packed(String text) => gzip.encode(utf8.encode(text));
String _about(int parts, [List<String> stamps = const [_stamp]]) => jsonEncode({
  'book': 'book',
  'writer': 'w',
  'phone': '',
  'app': '',
  'saved': '2026-01-01T00:00:00.000Z',
  'parts': parts,
  'stamps': stamps,
});

void main() {
  test('gives back what was written', () {
    final read = StateFile.decode(_name, StateFile.encode(_name, _state()));
    expect(read.parts.length, 4);
    expect(read.parts['plan/a/life'], const Part(_stamp, 'true'));
    expect(jsonDecode(read.parts['plan/a/name']!.value!), {
      'name': 'Pü\n\u2028sh',
    });
    expect(read.parts['plan/a/name']!.over, _stamp);
    expect(read.parts['plan/b/life'], const Part(_other, null));
    expect(read.parts['newer/thing']!.value, '{"x":[1,2.5]}');
    expect(
      (read.book, read.writer, read.phone, read.app, read.saved, read.skipped),
      (
        'book',
        'writer',
        'Phone "1"',
        '1.0.0',
        DateTime.utc(2026, 12, 31, 18, 15),
        0,
      ),
    );
  });

  test('the format stays as it is', () {
    // Files that are written today have to be readable for years. If this
    // fails, phones with an older app can no longer read what is written.
    final bytes = StateFile.encode(_name, _state());
    final lines = utf8.decode(bytes.sublist(0, 130), allowMalformed: true);
    expect(
      lines,
      startsWith('{"zenith":"state","format":1,"needs":1,"book":"book"}\n'),
    );
    final body = bytes.sublist(
      utf8.encode(lines.split('\n').first).length + 66,
    );
    expect(utf8.decode(gzip.decode(body)).split('\n'), [
      '{"book":"book","writer":"writer","phone":"Phone \\"1\\"",'
          '"app":"1.0.0","saved":"2026-12-31T18:15:00.000Z","parts":4,'
          '"stamps":["$_stamp","$_other"]}',
      '["newer/thing",1,{"x":[1,2.5]}]',
      '["plan/a/life",0,true]',
      '["plan/a/name",1,{"name":"Pü\\n\\u2028sh"},"$_stamp"]',
      '["plan/b/life",1,null]',
    ]);
  });

  final whole = StateFile.encode(_name, _state());

  test('cut off at any length it is refused', () {
    for (var length = 0; length < whole.length; length++) {
      expect(
        () => StateFile.decode(_name, whole.sublist(0, length)),
        throwsA(isA<BadFile>()),
        reason: '$length',
      );
    }
  });

  test('with any byte changed it is refused', () {
    for (var at = 0; at < whole.length; at++) {
      for (final change in [1, 0x80]) {
        final bytes = Uint8List.fromList(whole)..[at] ^= change;
        expect(
          () => StateFile.decode(_name, bytes),
          throwsA(isA<BadFile>()),
          reason: '$at',
        );
      }
    }
  });

  test('under another name it is refused', () {
    expect(
      () => StateFile.decode('state.b.w.2.r.zen', whole),
      throwsA(isA<BadFile>()),
    );
  });

  test('files of others are refused', () {
    for (final bytes in <List<int>>[
      [],
      [10],
      utf8.encode('Shopping list\nMilk\n' * 50),
      List.filled(5000, 0),
      _made({..._head, 'zenith': 'picture'}, _packed(_about(0))),
      _made({..._head}..remove('needs'), _packed(_about(0))),
      _made(_head, utf8.encode(_about(0))),
      _made(_head, _packed('')),
      _made(_head, _packed('[]')),
      _made(_head, _packed(_about(1))),
      _made(_head, _packed(_about(0, ['later']))),
      _made(_head, _packed('${_about(1)}\n["a/b",1,true]')),
      _made(_head, _packed('${_about(1)}\n["a/b",-1,true]')),
      _made(_head, _packed('${_about(1)}\n["a/b"]')),
      _made(_head, _packed('${_about(1)}\n{"a":1}')),
      _made(_head, _packed('${_about(1)}\n["a/b",0,1,"over"]')),
      _made(_head, _packed('${_about(2)}\n["a/b",0,1]\n["a/b",0,2]')),
      _made({..._head, 'book': 'other'}, _packed(_about(0))),
    ]) {
      expect(
        () => StateFile.decode(_name, Uint8List.fromList(bytes)),
        throwsA(isA<BadFile>()),
        reason: utf8.decode(bytes.take(200).toList(), allowMalformed: true),
      );
    }
  });

  test('a small file that unpacks to a huge one is refused', () {
    final zeros = gzip.encode(Uint8List(StateFile.mostBytes * 4 + 1));
    expect(zeros.length, lessThan(StateFile.mostBytes));
    expect(
      () => StateFile.decode(_name, _made(_head, zeros)),
      throwsA(
        isA<BadFile>().having((error) => error.reason, 'why', 'unpacked'),
      ),
    );
  });

  test('a newer format is told apart, whatever is in it', () {
    expect(
      () => StateFile.decode(
        _name,
        _made({..._head, 'needs': StateFile.format + 1}, [1, 2, 3]),
      ),
      throwsA(isA<TooNewFile>()),
    );
    // One that only adds something can be read.
    final read = StateFile.decode(
      _name,
      _made({..._head, 'format': 9, 'x': 1}, _packed(_about(0))),
    );
    expect(read.parts, isEmpty);
  });

  test('a part that the app could not read is left out, not the file', () {
    final read = StateFile.decode(
      _name,
      _made(
        _head,
        _packed(
          '${_about(2)}\n["weight/w",0,{"value":"a"}]\n["plan/a/life",0,true]',
        ),
      ),
    );
    expect(read.parts.keys, ['plan/a/life']);
    expect(read.skipped, 1);
  });

  test('an error says nothing of what is in the file', () {
    try {
      StateFile.decode(_name, _made(_head, _packed('Secret note {')));
      fail('was read');
    } on BadFile catch (error) {
      expect('$error', isNot(contains('Secret')));
    }
  });
}
