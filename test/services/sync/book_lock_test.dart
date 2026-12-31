import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/book_lock.dart';
import 'package:zenith/services/sync/crypt.dart';
import 'package:zenith/services/sync/envelope.dart';
import 'package:zenith/services/sync/file_name.dart';
import 'package:zenith/services/sync/part.dart';
import 'package:zenith/services/sync/recovery_key.dart';
import 'package:zenith/services/sync/stamp.dart';
import 'package:zenith/services/sync/state_file.dart';

const _book = 'bookbookbookbook';
const _stamp = '000000001-0000-aaaaaaaaaaaaaaaa';
const _quick = Hardness(memory: 8, rounds: 1);
final _name = StateName.of(
  book: _book,
  stamp: _stamp,
  random: 'randomrandomrand',
).text;

/// Puts the right checksum on a file that was changed, as anybody can.
Uint8List _mended(String name, Uint8List bytes) {
  final headEnd = bytes.indexOf(10);
  final body = bytes.sublist(headEnd + 66);
  final head = bytes.sublist(0, headEnd + 1);
  final sum = sha256.convert([...utf8.encode(name), 10, ...head, ...body]);
  return Uint8List.fromList([...head, ...utf8.encode('$sum\n'), ...body]);
}

/// A lock and a file, both of them locked, and what the bytes of the file say.
void main() {
  late Crypt crypt;
  late Uint8List key;
  late RecoveryKey recovery;
  late BookLock lock;
  late BookSeal seal;

  Future<BookLock> make(String password, {Uint8List? of, String? book}) =>
      BookLock.make(
        crypt,
        book: book ?? _book,
        key: of ?? key,
        password: password,
        recovery: recovery,
        now: DateTime.utc(2026),
        hardness: _quick,
      );

  setUpAll(() async {
    crypt = Crypt();
    key = crypt.random(Crypt.keyBytes);
    recovery = RecoveryKey.random(crypt);
    lock = await make('pass wörd');
    seal = BookSeal(crypt, key, lock);
  });

  PhoneState state([String book = _book]) => PhoneState(
    book: book,
    writer: 'aaaaaaaaaaaaaaaa',
    phone: 'Secret phone',
    app: '1.0.0',
    saved: DateTime.utc(2026),
    parts: const {'plan/a/name': Part(_stamp, '{"name":"Secret plan"}')},
  );

  Matcher isBad([String? reason]) => throwsA(
    isA<BadFile>().having((it) => it.reason, 'reason', reason ?? isNotEmpty),
  );

  group('the lock', () {
    test('opens with the password, and with the recovery key', () async {
      expect(await lock.openWithPassword(crypt, _book, 'pass wörd'), key);
      expect(lock.openWithRecovery(crypt, _book, recovery), key);
      final typed = RecoveryKey.parse(recovery.text)!;
      final read = BookLock.parse(jsonDecode(jsonEncode(lock.toJson())));
      expect(read.openWithRecovery(crypt, _book, typed), key);
      expect(await read.openWithPassword(crypt, _book, 'pass wörd'), key);
      expect(read.toJson(), lock.toJson());
    });

    test('opens with nothing else, and not for another book', () async {
      for (final password in ['', 'pass word', 'pass wörd ', 'Pass wörd']) {
        expect(await lock.openWithPassword(crypt, _book, password), isNull);
      }
      const other = 'otherotherothero';
      expect(await lock.openWithPassword(crypt, other, 'pass wörd'), isNull);
      expect(lock.openWithRecovery(crypt, other, recovery), isNull);
      final another = RecoveryKey.random(crypt);
      expect(lock.openWithRecovery(crypt, _book, another), isNull);
    });

    test('does not say which password or key it holds', () async {
      final again = await make('pass wörd');
      for (final field in ['salt', 'password', 'recovery']) {
        expect(again.toJson()[field], isNot(lock.toJson()[field]));
      }
      expect('${lock.toJson()}', isNot(contains(base64Encode(key))));
    });

    test('gets a new password and keeps the recovery key', () async {
      final next = await lock.withPassword(
        crypt,
        book: _book,
        key: key,
        password: 'new',
        hardness: _quick,
      );
      expect(await next.openWithPassword(crypt, _book, 'new'), key);
      expect(await next.openWithPassword(crypt, _book, 'pass wörd'), isNull);
      expect(next.openWithRecovery(crypt, _book, recovery), key);
      expect(next.salt, isNot(lock.salt));
    });

    test('is as hard as planned, if nothing else is said', () async {
      final hard = await BookLock.make(
        crypt,
        book: _book,
        key: key,
        password: 'x',
        recovery: recovery,
        now: DateTime.utc(2026),
      );
      expect(hard.toJson(), containsPair('memory', 65536));
      expect(hard.toJson(), containsPair('rounds', 3));
      expect(await hard.openWithPassword(crypt, _book, 'x'), key);
    });

    test('is refused if it would use up the phone, or is none', () {
      final good = lock.toJson();
      for (final (field, value) in <(String, Object?)>[
        ('memory', 256 * 1024 + 1),
        ('memory', 1 << 62),
        ('memory', 7),
        ('memory', -1),
        ('memory', 64.5),
        ('memory', null),
        ('rounds', 11),
        ('rounds', 0),
        ('way', 'scrypt'),
        ('stamp', 'later'),
        ('salt', ''),
        ('salt', '%'),
        ('salt', base64Encode(List.filled(17, 0))),
        ('password', base64Encode(List.filled(71, 0))),
        ('recovery', base64Encode(List.filled(73, 0))),
        ('recovery', 7),
      ]) {
        expect(
          () => BookLock.parse({...good, field: value}),
          throwsFormatException,
          reason: '$field $value',
        );
        expect(
          () => BookLock.parse({...good}..remove(field)),
          throwsFormatException,
        );
      }
      for (final other in [null, 1, 'x', <String, Object>{}, <Object>[]]) {
        expect(() => BookLock.parse(other), throwsFormatException);
      }
      expect(BookLock.parse({...good, 'more': 1}).toJson(), good);
      final heavy = {...good, 'memory': 256 * 1024, 'rounds': 10};
      expect(BookLock.parse(heavy).toJson(), heavy);
    });
  });

  group('a locked file', () {
    late Uint8List whole;
    setUpAll(() => whole = StateFile.encode(_name, state(), seal: seal));

    test('gives back what was written', () {
      final read = StateFile.decode(_name, whole, seal: seal);
      expect(read.parts, state().parts);
      expect(read.phone, 'Secret phone');
      expect(read.lock!.toJson(), lock.toJson());
      expect(StateFile.readLock(_name, whole).toJson(), lock.toJson());
    });

    test('says nothing but whose book it is and how it is locked', () {
      final [head, ...] = utf8.decode(whole, allowMalformed: true).split('\n');
      expect(jsonDecode(head), {
        'zenith': 'state',
        'format': 1,
        'needs': 1,
        'book': _book,
        'lock': lock.toJson(),
      });
      expect(latin1.decode(whole), isNot(contains('Secret')));
    });

    test('is never the same twice', () {
      final again = StateFile.encode(_name, state(), seal: seal);
      final from = whole.indexOf(10) + 66;
      final same = [
        for (var i = from; i < whole.length; i++)
          if (whole[i] == again[i]) i,
      ];
      expect(same.length, lessThan((whole.length - from) / 8));
    });

    test(
      'is refused with any byte changed, also with a checksum that fits',
      () {
        final headEnd = whole.indexOf(10);
        for (var at = 0; at < whole.length; at++) {
          for (final change in [1, 0x80]) {
            final bytes = Uint8List.fromList(whole)..[at] ^= change;
            for (final (what, file) in [
              ('changed', bytes),
              if (at < headEnd || at >= headEnd + 66)
                ('mended', _mended(_name, bytes)),
            ]) {
              expect(
                () => StateFile.decode(_name, file, seal: seal),
                throwsA(anyOf(isA<BadFile>(), isA<TooNewFile>())),
                reason: '$what at $at',
              );
            }
          }
        }
      },
    );

    test('is refused cut off at any length', () {
      for (var length = 0; length < whole.length; length++) {
        final cut = whole.sublist(0, length);
        expect(
          () => StateFile.decode(_name, cut, seal: seal),
          isBad(),
          reason: '$length',
        );
      }
    });

    test('is refused under the name of another, and in another head', () async {
      final other = _name.replaceFirst('random', 'rendom');
      expect(
        () => StateFile.decode(other, _mended(other, whole), seal: seal),
        isBad('another key'),
      );
      // The lock of another day, also a right one.
      final lines = utf8.decode(whole, allowMalformed: true).split('\n');
      final head = jsonDecode(lines.first) as Map<String, Object?>;
      head['lock'] = (await make('another')).toJson();
      final swapped = Uint8List.fromList([
        ...utf8.encode(jsonEncode(head)),
        ...whole.sublist(whole.indexOf(10)),
      ]);
      expect(
        () => StateFile.decode(_name, _mended(_name, swapped), seal: seal),
        isBad('another key'),
      );
    });

    test('is refused with the key of another book', () async {
      final other = BookSeal(crypt, crypt.random(Crypt.keyBytes), lock);
      expect(
        () => StateFile.decode(_name, whole, seal: other),
        isBad('another key'),
      );
      // Locked with the right key, but says in it that it is of another book.
      final wrong = StateFile.encode(
        _name,
        state('otherotherothero'),
        seal: seal,
      );
      final parts = utf8.decode(wrong, allowMalformed: true).split('\n');
      expect(parts.first, contains('otherotherothero'));
    });

    test('and an open one never take the place of each other', () {
      final open = StateFile.encode(_name, state());
      expect(
        () => StateFile.decode(_name, open, seal: seal),
        isBad('not locked'),
      );
      expect(() => StateFile.decode(_name, whole), isBad('locked'));
      expect(() => StateFile.readLock(_name, open), isBad('not locked'));
      expect(StateFile.isLocked(_name, open), isFalse);
      expect(StateFile.isLocked(_name, whole), isTrue);
    });

    test('that another program made can be read, now and in years', () async {
      // Made with libsodium, from the description of the format alone. If this
      // fails, nobody can open the files that are out there.
      const name =
          'state.bookbookbookbook.aaaaaaaaaaaaaaaa.000000002-0000.'
          'randomrandomrand.zen';
      final bytes = base64Decode(_foreign);
      final foreign = StateFile.readLock(name, bytes);
      final byPassword = await foreign.openWithPassword(
        crypt,
        _book,
        'pass wörd',
      );
      final typed = RecoveryKey.parse(
        '006H-M9SM-8575-PT3N-GA7S-SADP-RF8D-VTP6',
      )!;
      expect(byPassword, List.generate(32, (i) => 255 - i));
      expect(foreign.openWithRecovery(crypt, _book, typed), byPassword);
      final read = StateFile.decode(
        name,
        bytes,
        seal: BookSeal(crypt, byPassword!, foreign),
      );
      expect((read.phone, read.lock!.stamp), ('Pixel', _stamp));
      expect(read.parts, const {
        'plan/a/life': Part(_stamp, 'true'),
        'plan/a/name': Part(_stamp, '{"name":"Püsh"}'),
      });
      expect(Stamp.isValid(read.lock!.stamp), isTrue);
    });
  });
}

const _foreign =
    'eyJ6ZW5pdGgiOiJzdGF0ZSIsImZvcm1hdCI6MSwibmVlZHMiOjEsImJvb2siOiJib29rYm9v'
    'a2Jvb2tib29rIiwibG9jayI6eyJzdGFtcCI6IjAwMDAwMDAwMS0wMDAwLWFhYWFhYWFhYWFh'
    'YWFhYWEiLCJ3YXkiOiJhcmdvbjJpZCIsIm1lbW9yeSI6MTAyNCwicm91bmRzIjoyLCJzYWx0'
    'IjoiQUFFQ0F3UUZCZ2NJQ1FvTERBME9Edz09IiwicGFzc3dvcmQiOiJBUWdQRmgwa0t6STVR'
    'RWRPVlZ4amFuRjRmNGFObEp1aVpTRTRYaWJBbEdiLzN4U3E5OEY5eWE5U25UNDRuUS9Lc3Qr'
    'L1NLcFEwbVFsbERSVjhrZlpoMnJHNVRKOWNjbnoiLCJyZWNvdmVyeSI6IkFna1FGeDRsTERN'
    'NlFVaFBWbDFrYTNKNWdJZU9sWnlqTFNPMkE0bGNwdjJPWmhYWjlUaWZjNFNnanN6Mk1XTkxa'
    'eWUwVWsydVJueXJEeUpCWDRFSHROeTMxWmtMU1pDMiJ9fQoxMWY4NWYyMzgzNGQzOTU5ZGRm'
    'ZGZlYmJkODUzZGU4OTFhYjY4OWQ3NTdiMDQyMTk1NTIwNWFhNzNjM2VmZWMxCgMKERgfJi00'
    'O0JJUFdeZWxzeoGIj5adpC+AiTKiMA4/U7dBKxtk0vT25Yk2ciECAleoh0p8UrKoSvFWpjjZ'
    'iATQjZ1Xso2sRbbuKRWVVOrRrOMQrHgYFQqF+uyWAUYcKmp77aSozDFBHy4ylQvUL/oA/p4V'
    'oB70RzPMF+A+rxxzqy0yK19kx3KPB49/SHfwSwpj+OAvs4x56iTA1SlGqQRy83RwkoR9Lu2Y'
    'SFXX2P4l8GNydscmwKgsBitP7L5dk4WVlBBVNtRro0bRmAnpcIDk';
