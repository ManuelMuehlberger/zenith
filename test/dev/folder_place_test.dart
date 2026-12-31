import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/folder_place.dart';
import 'package:zenith/services/sync/place.dart';

void main() {
  test('keeps files in a folder', () async {
    final folder = Directory.systemTemp.createTempSync('zenith_place');
    final place = FolderPlace(folder.path);
    expect(await place.list(), isEmpty);
    await place.write('a', Uint8List.fromList([1, 2]));
    expect(await place.list(), [(name: 'a', size: 2)]);
    expect(await place.read('a'), [1, 2]);
    await place.delete('a');
    await place.delete('a');
    expect(await place.list(), isEmpty);

    folder.deleteSync();
    final gone = throwsA(
      isA<PlaceError>().having(
        (error) => error.problem,
        'problem',
        PlaceProblem.gone,
      ),
    );
    await expectLater(place.list(), gone);
    await expectLater(place.read('a'), gone);
    await expectLater(place.write('a', Uint8List(1)), gone);
  });
}
