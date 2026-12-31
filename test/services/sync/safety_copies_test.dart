import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/database_safety.dart';
import 'package:zenith/services/sync/safety_copies.dart';

import '../merge/merge_fixtures.dart';
import '../merge/merge_harness.dart';

void main() {
  final harness = MergeHarness();
  setUp(harness.setUp);
  tearDown(harness.tearDown);

  SafetyCopies copies() => SafetyCopies.of(harness.live);

  test('each copy has its own name, and only the last ones stay', () async {
    await harness.phoneHas(Data()..workout('w'));
    expect(await copies().list(), isEmpty);
    final names = [for (var i = 0; i < 11; i++) await copies().make()];
    expect(names.toSet(), hasLength(11));
    // From the oldest on, not by the letters of the name.
    expect(await copies().list(), names);
    await copies().thin();
    expect(await copies().list(), names.sublist(8));
    await copies().remove(names.last);
    expect(await copies().list(), names.sublist(8, 10));
  });

  test('other files are left alone', () async {
    await harness.phoneHas(Data());
    final other = File('${harness.live}.before-sync-notes')
      ..writeAsStringSync('');
    await copies().make();
    expect(await copies().list(), ['before-sync-1']);
    await copies().thin();
    expect(other.existsSync(), isTrue);
  });

  test('a database that is damaged or has no profile is no copy', () async {
    await harness.phoneHas(Data.empty());
    await expectLater(copies().make(), throwsA(isA<NoSafetyCopy>()));
    File(harness.live).writeAsStringSync('not a database');
    await expectLater(copies().make(), throwsA(isA<NoSafetyCopy>()));
    expect(await copies().list(), isEmpty);
    expect(DatabaseFiles(harness.live).lastGood, isNot(contains('before')));
  });
}
