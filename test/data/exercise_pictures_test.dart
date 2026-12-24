import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:zenith/data/exercise_pictures.dart';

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
}
