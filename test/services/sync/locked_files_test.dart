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

/// A state file and a picture, whole and as the app wrote them once. Never make
/// them again: if this fails, nobody can open the files that are out there.
void main() {
  test('files that were locked once can still be opened', () async {
    final made =
        jsonDecode(File('test/fixtures/locked_files.json').readAsStringSync())
            as Map<String, Object?>;
    Uint8List bytes(String field) => base64Decode(made[field]! as String);
    final crypt = Crypt();
    final name = made['state']! as String;
    final lock = StateFile.readLock(name, bytes('stateBytes'));
    // As hard as the app makes it, with 64 MiB beside the app.
    expect((lock.hardness.memory, lock.hardness.rounds), (65536, 3));

    final key = await lock.openWithPassword(crypt, _book, 'pass wörd');
    final recovery = RecoveryKey.parse(made['recovery']! as String)!;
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

    final picture = made['picture']! as String;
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
