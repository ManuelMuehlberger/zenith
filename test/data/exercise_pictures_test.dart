import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:zenith/data/exercise_pictures.dart';

import '../helpers/pictures.dart';
import '../helpers/test_database.dart';

void main() {
  useTestDatabase();

  late ExercisePictures pictures;
  late Directory documents;
  late Directory temp;

  setUp(() async {
    pictures = ExercisePictures();
    await pictures.open();
    documents = await getApplicationDocumentsDirectory();
    temp = Directory.systemTemp.createTempSync('zenith_picked');
  });
  tearDown(() => temp.deleteSync(recursive: true));

  File picked(String name) =>
      File('${temp.path}/$name')..writeAsStringSync(name);

  File kept(String name) =>
      File('${documents.path}/${ExercisePictures.folder}/$name');

  test('a picked file is copied and only its name is kept', () async {
    final source = picked('My Photo.JPG');

    final name = await pictures.keep(source.path);
    source.deleteSync();

    expect(name, endsWith('.jpg'));
    expect(name, isNot(contains('/')));
    expect(pictures.shown(name), kept(name).path);
  });

  test('the ending follows the content, which shrinking can change', () async {
    Future<String> keep(String name, List<int> content) => pictures.keep(
      (File('${temp.path}/$name')..writeAsBytesSync(content)).path,
    );

    expect(await keep('a.heic', [0xFF, 0xD8, 0xFF, 0xE0]), endsWith('.jpg'));
    expect(await keep('b.jpg', [0x89, 0x50, 0x4E, 0x47]), endsWith('.png'));
    expect(await keep('c.gif', [0xFF, 0xD8, 0xFF, 0xDB]), endsWith('.jpg'));
    expect(await keep('d', [0x47, 0x49, 0x46, 0x38]), endsWith('.gif'));
    expect(await keep('e.WEBP', [0x52, 0x49]), endsWith('.webp'));
  });

  test('only covers that nothing shows are removed', () async {
    final used = await pictures.keep(
      picked('a.jpg').path,
      prefix: ExercisePictures.coverPrefix,
    );
    final unused = await pictures.keep(
      picked('b.jpg').path,
      prefix: ExercisePictures.coverPrefix,
    );
    final exercise = await pictures.keep(picked('c.jpg').path);

    var asked = 0;
    Future<bool> refuse() async => ++asked == 0;
    await pictures.removeUnusedCovers({used, unused}, mayRemove: refuse);
    expect(asked, 0, reason: 'nobody is asked at every start');
    await pictures.removeUnusedCovers({used}, mayRemove: refuse);
    expect((asked, kept(unused).existsSync()), (1, true));
    await pictures.removeUnusedCovers({used});

    expect(kept(used).existsSync(), isTrue);
    expect(kept(unused).existsSync(), isFalse);
    expect(kept(exercise).existsSync(), isTrue);
    expect(pictures.directory, kept(used).parent.path);
  });

  test('a copy that fails throws and leaves nothing', () async {
    await expectLater(
      pictures.keep('${temp.path}/gone.png'),
      throwsA(isA<FileSystemException>()),
    );
    expect(
      Directory('${documents.path}/${ExercisePictures.folder}').listSync(),
      isEmpty,
    );
  });

  test('older data shows its first readable picture, else none', () async {
    final old = picked('old.png').path;
    final name = await pictures.keep(picked('new.png').path);

    expect(pictures.shown(old), old);
    expect(pictures.shown('file://$old'), old);
    expect(pictures.shown('["/nowhere.png", "$old"]'), old);
    expect(pictures.shown('["gone.png", "$name"]'), kept(name).path);
    expect(pictures.shown('["/nowhere.png"]'), isNull);
    expect(pictures.shown('assets/bench.png'), isNull);
    expect(pictures.shown(''), isNull);
    expect(pictures.shown('[]'), isNull);
  });

  test('removes only its own files that nothing shows', () async {
    final old = picked('old.png').path;
    final shared = await pictures.keep(picked('a.png').path);
    final dropped = await pictures.keep(picked('b.png').path);

    await pictures.remove(
      ['["$old", "$shared"]', dropped],
      used: ['["$shared"]'],
    );

    expect(File(old).existsSync(), isTrue);
    expect(kept(shared).existsSync(), isTrue);
    expect(kept(dropped).existsSync(), isFalse);
  });

  test('a file that older data names by its path stays', () async {
    final name = await pictures.keep(picked('a.png').path);

    await pictures.remove([name], used: [kept(name).path]);

    expect(kept(name).existsSync(), isTrue);
  });

  test('a picture is stored without the place', () async {
    final taken = File('${temp.path}/photo.jpg')
      ..writeAsBytesSync(jpegWithPlace());

    final name = await pictures.keep(taken.path);

    expect(tellsThePlace(kept(name).readAsBytesSync()), isFalse);
    // The file of the user stays as it is.
    expect(tellsThePlace(taken.readAsBytesSync()), isTrue);
  });

  group('the stored pictures are cleaned once', () {
    File mark() => File('${documents.path}/${ExercisePictures.cleanedMark}');

    File store(String path) => File('${documents.path}/$path')
      ..createSync(recursive: true)
      ..writeAsBytesSync(jpegWithPlace());

    test('those of the folder and those shown elsewhere', () async {
      final inFolder = store('${ExercisePictures.folder}/a.jpg');
      final old = store('old.jpg');
      final plain = kept('b.gif')..writeAsStringSync('GIF');
      final halfWritten = kept('a.jpg.clean')..writeAsStringSync('half');

      await pictures.cleanStored(['a.jpg', old.path, '/nowhere.jpg', '']);

      expect(tellsThePlace(inFolder.readAsBytesSync()), isFalse);
      expect(tellsThePlace(old.readAsBytesSync()), isFalse);
      expect(plain.readAsStringSync(), 'GIF');
      expect(halfWritten.existsSync(), isFalse);
      expect(mark().existsSync(), isTrue);

      // Not a second time.
      final later = store('${ExercisePictures.folder}/later.jpg');
      await pictures.cleanStored([]);
      expect(tellsThePlace(later.readAsBytesSync()), isTrue);
    });

    test('only those in the storage of the app', () async {
      // As on a phone: the documents folder beside the cache of the app.
      final app = Directory('${temp.path}/app');
      final own = Directory('${app.path}/documents')
        ..createSync(recursive: true);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => own.path,
          );
      final phone = ExercisePictures();
      await phone.open();
      File place(String path) => File('${temp.path}/$path')
        ..createSync(recursive: true)
        ..writeAsBytesSync(jpegWithPlace());
      final original = place('gallery/holiday.jpg');
      final cached = place('app/cache/picked.jpg');
      final link = Link('${app.path}/cache/link.jpg')
        ..createSync(original.path);

      await phone.cleanStored([
        original.path,
        '${own.path}/../../gallery/holiday.jpg',
        link.path,
        'file://${cached.path}',
      ]);

      expect(original.readAsBytesSync(), jpegWithPlace());
      expect(tellsThePlace(cached.readAsBytesSync()), isFalse);
      expect(
        File('${own.path}/${ExercisePictures.cleanedMark}').existsSync(),
        isTrue,
      );
    });

    test('again at the next start if one could not be written', () async {
      final picture = store('${ExercisePictures.folder}/a.jpg');
      // A folder in the way of the new file.
      final inTheWay = Directory('${picture.path}.clean')..createSync();

      await pictures.cleanStored([]);

      expect(mark().existsSync(), isFalse);
      expect(tellsThePlace(picture.readAsBytesSync()), isTrue);
      inTheWay.deleteSync();
      await pictures.cleanStored([]);
      expect(tellsThePlace(picture.readAsBytesSync()), isFalse);
      expect(mark().existsSync(), isTrue);
    });

    test('also without any picture', () async {
      await pictures.cleanStored([]);

      expect(mark().existsSync(), isTrue);
    });
  });
}
