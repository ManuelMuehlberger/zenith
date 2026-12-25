import 'package:zenith/dev/sample_stores.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/stores.dart';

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
    // These names come from the phones.
    expect(
      [for (final target in LiveTarget.values) target.name],
      ['workout', 'finish', 'addExercise'],
    );
    expect(stores.session.catchUp, isA<Future<void> Function()>());
    expect(BackupResult.values, hasLength(5));
    expect(stores.session, isA<SessionStore>());
    expect(stores.session.cardioOf, isA<CardioClock? Function(String)>());
    // A swap can leave out what is in the workout.
    expect(
      stores.exercises.alternativesFor,
      isA<List<ExerciseInfo> Function(String, {Set<String> without})>(),
    );
    expect(stores.plans, isA<PlanStore>());
  });

  test('the reader of insights knows the best of an exercise', () {
    final InsightsReader insights = SampleStores().insights;

    expect(insights.bestOf('never'), isNull);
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
