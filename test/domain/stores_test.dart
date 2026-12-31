import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/stores.dart';

import '../helpers/gold.dart';

void main() {
  test('the stores travel together and read the clock', () {
    final fake = _Fake();
    final stores = AppStores(
      profile: fake,
      exercises: fake,
      plans: fake,
      session: fake,
      history: fake,
      insights: fake,
      backup: _FakeBackup(),
    );

    expect(stores.now().year, greaterThan(2000));
    expect(stores.debug, isNull);
    expect(stores.liveTarget, isNull);
    expect(stores.health, isNull);
    expect(stores.phone, isNull);
    expect(stores.autoBackup, isNull);
    expect(HealthIssue.values, hasLength(4));
    // These names come from the phones.
    expect(
      [for (final target in LiveTarget.values) target.name],
      ['workout', 'finish', 'addExercise'],
    );
    expect(stores.session.catchUp, isA<Future<void> Function()>());
    expect(
      stores.session.changeSet,
      isA<Future<void> Function(String, String, SetEntry)>(),
    );
    expect(stores.session.chooseLighter, isA<Future<void> Function(int)>());
    expect(BackupResult.values, hasLength(6));
    // Without a backup there is nothing to add or to close.
    expect(
      stores.backup.open,
      isA<Future<({BackupResult result, OpenBackup? backup})> Function()>(),
    );
    expect(stores.session, isA<SessionStore>());
    expect(stores.session.cardioOf, isA<CardioClock? Function(String)>());
    expect(
      stores.exercises.closestTo,
      isA<List<ExerciseInfo> Function(String)>(),
    );
    expect(stores.plans, isA<PlanStore>());
    expect(SampleStores().exercises.restorerOf, isA<Undo Function(String)>());
  });

  test('a first start begins with the usual settings', () {
    final start = SampleStores().profile.newProfile;

    expect((start.name, start.restSeconds, start.highestLevel), ('', 120, 20));
  });

  test('the phone vibrates on touch until it is switched off', () async {
    final PhoneStore phone = SampleStores().phone!;
    expect(phone.vibratesOnTouch, isTrue);

    await phone.chooseVibration(false);

    expect(phone.vibratesOnTouch, isFalse);
  });

  test('what was taken over says how to take it back', () async {
    final stores = SampleStores();
    stores.data.unsaved = stores.plans.draftPlan();

    final TakenOver taken = (await stores.plans.storeUnsaved())!;

    expect(taken.name, 'Workout');
    expect(taken.isNew, isTrue);
    await taken.undo();
    expect(stores.plans.restorerOf(stores.data.plans.first.id), isNotNull);
    expect(stores.plans.restorerOf('gone'), isNull);
  });

  test('only a running workout says where it came from', () async {
    final SessionStore session = SampleStores().session;
    expect(session.trace, isNull);

    await session.start(SampleStores().plans.plans.first);

    expect(session.trace!.plan, isNotEmpty);
  });

  test('the reader of insights knows the best of an exercise', () {
    final InsightsReader insights = SampleStores().insights;

    expect(insights.bestOf('never'), isNull);
    expect(insights.rings().muscles, isNotEmpty);
  });

  test('the insights tell the jump of a workout not saved yet', () {
    final stores = SampleStores(
      variant: SampleVariant.running,
      now: () => DateTime(2026, 12, 22, 18),
    );
    greatJump((stores.session as SampleSessionStore).data);

    final jump = stores.insights.jumpOf(stores.session.preview())!;

    expect(jump.moment.exercise!.name, 'Front squat');
  });

  test('the automatic backup names its place while it is on', () async {
    final AutoBackupStore backup = SampleStores().sampleAutoBackup;
    expect((backup.place, backup.placeName), (null, null));

    final setUp = backup.setUp();
    expect(setUp.places, [BackupPlace.server]);
    await setUp.connect(address: 'cloud.example', name: 'sam', password: 'p');
    await setUp.begin();

    expect(backup.place, BackupPlace.server);
    expect(backup.placeName, 'cloud.example');
    expect(backup.isOnlyHere, isFalse);
  });

  test('a part is asked of the volume by name', () {
    final report = SampleStores().insights.volume(
      Timeframe.days7,
      muscle: Muscle.core,
      part: MusclePart.abs,
    );

    expect(report.part, MusclePart.abs);
  });
}

class _Fake
    implements
        ProfileStore,
        ExerciseStore,
        PlanStore,
        SessionStore,
        HistoryStore,
        InsightsReader {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeBackup implements BackupStore {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
