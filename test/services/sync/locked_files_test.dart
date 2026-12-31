import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/book_lock.dart';
import 'package:zenith/services/sync/crypt.dart';
import 'package:zenith/services/sync/file_name.dart';
import 'package:zenith/services/sync/part.dart';
import 'package:zenith/services/sync/recovery_key.dart';
import 'package:zenith/services/sync/state_file.dart';
import 'package:zenith/services/sync/sync_pictures.dart';

const _book = 'bookbookbookbook';
const _stamp = '000000001-0000-aaaaaaaaaaaaaaaa';

/// Whole files as the app writes them, kept from both libraries it had: first
/// `cryptography`, then libsodium. Each library has opened those of the other.
/// Never make them again. If this fails, nobody can open the files out there.
void main() {
  final made =
      jsonDecode(File('test/fixtures/locked_files.json').readAsStringSync())
          as List<Object?>;

  test('there are files of both libraries', () {
    expect(
      [for (final file in made) (file! as Map)['by']],
      ['cryptography', 'libsodium'],
    );
  });

  for (final file in made.cast<Map<String, Object?>>()) {
    test('opens the files of ${file['by']}', () async {
      Uint8List bytes(String field) => base64Decode(file[field]! as String);
      final crypt = Crypt();
      final name = file['state']! as String;
      final lock = StateFile.readLock(name, bytes('stateBytes'));
      // As hard as the app makes it, with 64 MiB beside the app.
      expect(lock.hardness.memory, const Hardness().memory);
      expect(lock.hardness.rounds, const Hardness().rounds);

      final key = await lock.openWithPassword(crypt, _book, 'pass wörd');
      final recovery = RecoveryKey.parse(file['recovery']! as String)!;
      expect(key, hasLength(Crypt.keyBytes));
      expect(lock.openWithRecovery(crypt, _book, recovery), key);
      expect(await lock.openWithPassword(crypt, _book, 'pass word'), isNull);

      final seal = BookSeal(crypt, key!, lock);
      final state = StateFile.decode(name, bytes('stateBytes'), seal: seal);
      expect((state.phone, state.skipped), ('Pixel', 0));
      expect(state.parts, {
        for (var i = 0; i < 40; i++)
          'plan/$i/name': Part(_stamp, '{"name":"Püsh $i"}'),
      });

      final picture = file['picture']! as String;
      expect(
        PictureName.parse(picture)!.picture,
        PictureName.keyOf('cover_1.jpg', book: _book, seal: seal),
      );
      expect(
        SyncPictures.decode(picture, bytes('pictureBytes'), seal: seal),
        List.generate(1000, (i) => i * i % 251),
      );
    });
  }
}
