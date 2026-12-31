import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/place.dart';

/// What the engine relies on, the same for every kind of place.
void holdsPlaceContract(Future<Place> Function() make) {
  late Place place;
  setUp(() async => place = await make());

  final bytes = Uint8List.fromList([for (var i = 0; i < 1000; i++) i % 256]);

  Matcher isGone() => throwsA(
    isA<PlaceError>().having((it) => it.problem, 'problem', PlaceProblem.gone),
  );

  test('a new place is empty', () async {
    expect(await place.list(), isEmpty);
  });

  test('gives back every byte, and lists the size if any', () async {
    await place.write('a.zen', bytes);
    await place.write('b.zen', Uint8List.fromList([10, 13, 0]));
    expect(await place.read('a.zen'), bytes);
    expect(await place.read('b.zen'), [10, 13, 0]);
    final listed = {
      for (final file in await place.list()) file.name: file.size,
    };
    expect(listed.keys, unorderedEquals(['a.zen', 'b.zen']));
    expect(listed['a.zen'], anyOf(isNull, bytes.length));
  });

  test('says that a file is gone, and deletes one that is', () async {
    await expectLater(place.read('none.zen'), isGone());
    await place.write('a.zen', bytes);
    await place.delete('a.zen');
    expect(await place.list(), isEmpty);
    await expectLater(place.read('a.zen'), isGone());
    // The answer to the first try can be lost.
    await place.delete('a.zen');
  });
}
