import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/state_file.dart';
import 'package:zenith/services/sync/sync_engine.dart';

import 'faulty_place.dart';
import 'random_edits.dart';
import 'sync_phones.dart';
import 'sync_world.dart';

/// Every fault in every call to the place, and the app closed at every step.
/// The run has everything to do: something is new on this phone, something came
/// from the others, a version loses and a plan is deleted.
void main() {
  final lab = PhoneLab();
  late SyncWorld world;
  late SyncedPhone a;
  late SyncedPhone b;
  late ({
    Map<String, Uint8List> a,
    Map<String, Uint8List> b,
    Map<String, Uint8List> place,
    String identity,
    DateTime time,
  })
  start;

  /// What both phones have if nothing goes wrong.
  late Map<String, List<String>> expected;
  late Map<String, int> callsOfRun;
  late int stepsOfRun;

  Future<void> make(SyncedPhone phone, List<String> kinds) async {
    for (final kind in kinds) {
      world.time = world.time.add(const Duration(minutes: 1));
      await phone.edit(kind);
    }
  }

  Future<SyncReport> sync(SyncedPhone phone) async {
    world.time = world.time.add(const Duration(minutes: 1));
    return phone.sync();
  }

  Future<void> goBack() async {
    await a.phone.startWith(start.a);
    await b.phone.startWith(start.b);
    world.place
      ..faultOf = null
      ..files.clear()
      ..files.addAll(start.place)
      ..calls.clear();
    world.time = start.time;
    a
      ..identity.writer = start.identity
      ..onStep = null
      ..restart();
    b.restart();
  }

  setUp(() async {
    await lab.setUp();
    world = SyncWorld(lab, 3);
    a = await world.phone('a');
    b = await world.phone('b');
    await setUpProfile(a.phone);
    await make(a, ['folder', 'plan', 'plan', 'plan', 'finish', 'exercise']);
    await sync(a);
    await sync(b);
    await sync(a);
    await make(b, ['renamePlan', 'deletePlan', 'finish', 'folder', 'weight']);
    await make(a, ['renamePlan', 'changePlan', 'finish', 'correct', 'weight']);
    await sync(b);
    start = (
      a: a.phone.filesNow,
      b: b.phone.filesNow,
      place: {...world.place.files},
      identity: a.identity.writer!,
      time: world.time,
    );

    stepsOfRun = 0;
    world.place.calls.clear();
    a.onStep = ({required isInTransaction}) async => stepsOfRun++;
    expect((await sync(a)).outcome, SyncOutcome.done);
    callsOfRun = {};
    for (final call in world.place.calls) {
      final kind = call.split(' ').first;
      callsOfRun[kind] = (callsOfRun[kind] ?? 0) + 1;
    }
    a.onStep = null;
    await sync(b);
    await sync(a);
    expected = await a.content;
    expectSameContent(await b.content, expected);
  });
  tearDown(lab.tearDown);

  /// Goes on without any fault, and holds that all is as if there was none.
  Future<void> expectAllIsWell(String what) async {
    a.onStep = null;
    world.place.faultOf = null;
    // The workouts of this phone were never gone, whatever happened.
    for (var i = 0; i < 2; i++) {
      await sync(a);
      await sync(b);
    }
    expectSameContent(await a.content, expected, reason: '$what, phone a');
    expectSameContent(await b.content, expected, reason: '$what, phone b');
    for (final MapEntry(:key, :value) in world.place.files.entries) {
      expect(
        () => StateFile.decode(key, value),
        returnsNormally,
        reason: '$what left a half file',
      );
    }
    world.place.calls.clear();
    expect((await sync(a)).isChanged, isFalse, reason: what);
    expect(world.place.calls, ['list'], reason: what);
  }

  for (final (kind, faults) in [
    ('list', [Fault.offline, Fault.refused, Fault.lostAnswer]),
    ('read', [Fault.offline, Fault.refused, Fault.lostAnswer, Fault.cutAnswer]),
    ('write', [Fault.offline, Fault.refused, Fault.full]),
    ('write', [Fault.halfFile, Fault.halfFileSaidWhole, Fault.lostAnswer]),
    ('write', [Fault.nothingSaidWhole]),
  ]) {
    final names = [for (final fault in faults) fault.name].join(', ');
    test('in every $kind: $names', () async {
      expect(callsOfRun, {'list': 1, 'read': 2, 'write': 1});
      for (var at = 0; at < callsOfRun[kind]!; at++) {
        for (final fault in faults) {
          // Once, and then all the time for a few runs.
          for (final runs in [1, 3]) {
            await goBack();
            final what = '${fault.name} in $kind $at, $runs runs';
            for (var run = 0; run < runs; run++) {
              var call = 0;
              world.place.faultOf = (called) =>
                  called == kind && call++ == at ? fault : null;
              try {
                await sync(a);
              } on PlaceError {
                // As a run may end.
              }
            }
            await expectAllIsWell(what);
          }
        }
      }
    });
  }

  test('every fault while a half file is removed', () async {
    for (final fault in [Fault.offline, Fault.refused, Fault.lostAnswer]) {
      await goBack();
      world.place.faultOf = (kind) => kind == 'write' ? Fault.halfFile : null;
      await expectLater(sync(a), throwsA(isA<PlaceError>()));
      world.place.faultOf = (kind) => kind == 'delete' ? fault : null;
      await expectLater(sync(a), throwsA(isA<PlaceError>()));
      await expectAllIsWell('${fault.name} in delete');
    }
  });

  const parts = 4;
  for (var part = 0; part < parts; part++) {
    test('the app is closed at a step, and again in the next run, '
        '${part + 1} of $parts', () async {
      expect(stepsOfRun, greaterThan(12));
      a.phone.waitsForDisk = true;
      for (var at = part; at < stepsOfRun; at += parts) {
        for (final again in [null, at ~/ 2]) {
          await goBack();
          for (final killAt in [at, ?again]) {
            var step = 0;
            Map<String, Uint8List>? onDisk;
            a.onStep = ({required isInTransaction}) async {
              if (step++ != killAt) return;
              onDisk = a.phone.filesNow;
              throw Killed();
            };
            try {
              await sync(a);
            } on Killed {
              await a.phone.startWith(onDisk!);
              a.restart();
            }
          }
          await expectAllIsWell('closed at $at, then at $again');
        }
      }
    });
  }
}
