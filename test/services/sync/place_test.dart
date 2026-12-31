import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/place.dart';

import 'faulty_place.dart';
import 'place_contract.dart';

void main() {
  group('the place in memory that the tests use', () {
    holdsPlaceContract(() async => FaultyPlace(Random(1)));
  });

  test('an error names its kind, and nothing of the place', () {
    expect('${const PlaceError(PlaceProblem.refused)}', 'PlaceError: refused');
  });
}
