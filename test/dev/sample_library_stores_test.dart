import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/similarity.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/stores.dart';

void main() {
  late SampleStores stores;
  late int heard;

  setUp(() {
    stores = SampleStores();
    heard = 0;
  });

  test('every store tells its listeners about every change', () async {
    void listener() => heard++;
    stores.insights.addListener(listener);
    stores.plans.addListener(listener);

    await stores.profile.save(const Profile(name: 'Sam'));

    expect(heard, 2);
    stores.insights.removeListener(listener);
    await stores.profile.saveBodyWeight(79);
    expect(heard, 3);
    expect(stores.profile.profile!.name, 'Sam');
  });

  test('a first start begins with a gym of the usual kind', () {
    expect(SampleStores().profile.newProfile.platesOffKg, [15]);
  });

  test('a past body weight is changed, deleted and put back', () async {
    List<double> kgs() => [
      for (final entry in stores.insights.bodyWeight(Timeframe.all).entries)
        entry.kg,
    ];
    final before = kgs();
    final day = stores.insights.bodyWeight(Timeframe.all).entries.first.date;

    final undo = await stores.profile.changeBodyWeight(day, 70);
    expect(kgs(), [70, ...before.skip(1)]);
    await undo();
    expect(kgs(), before);

    await stores.profile.changeBodyWeight(day, null);
    expect(kgs(), [...before.skip(1)]);
  });

  test('own exercises are created, changed and deleted', () async {
    final exercises = stores.exercises;
    const draft = OwnExerciseDraft(
      name: ' Zercher squat ',
      main: Muscle.quads,
      equipment: Equipment.barbell,
    );

    final created = await exercises.create(draft);
    expect(created.name, 'Zercher squat');
    expect(created.isOwn, isTrue);
    expect(exercises.isNameTaken('zercher SQUAT'), isTrue);

    await exercises.update(
      created.id,
      const OwnExerciseDraft(name: 'Zercher', main: Muscle.glutes),
    );
    expect(exercises.byId(created.id)!.main, Muscle.glutes);

    final plan = stores.plans.plans.first;
    await stores.plans.savePlan(
      WorkoutPlan(
        id: plan.id,
        name: plan.name,
        style: plan.style,
        color: plan.color,
        exercises: [...plan.exercises, stores.plans.plannedFor(created)],
      ),
    );
    int planned() => stores.plans.plans.first.exercises.length;

    final undo = await exercises.delete(created.id);
    expect(exercises.byId(created.id), isNull);
    expect(exercises.deleted.single.id, created.id);
    expect(planned(), plan.exercises.length);
    await undo();
    expect(exercises.byId(created.id), isNotNull);
    expect(planned(), plan.exercises.length + 1);

    await exercises.delete(created.id);
    await exercises.bringBack(created.id);
    expect(exercises.byId(created.id), isNotNull);
    expect(planned(), plan.exercises.length);
  });

  test('exercises are filtered and the closest ones come first', () {
    final exercises = stores.exercises;

    expect(
      exercises.search('', muscle: Muscle.back, equipment: Equipment.cable),
      hasLength(1),
    );
    expect(exercises.search('', cardioOnly: true), hasLength(4));
    final closest = exercises.closestTo('bench-press');
    expect(closest, hasLength(exercises.all.length - 1));
    expect(closest.take(2).map((e) => e.main), [Muscle.chest, Muscle.chest]);
    expect(exercises.closestTo('treadmill').first.kind, ExerciseKind.cardio);
    expect(exercises.closestTo('missing'), isEmpty);
    expect(exercises.all.first.name, 'Barbell row');
  });

  test('the closest ones learn from the switches', () {
    final exercises = stores.exercises;
    final squat = exercises.all.firstWhere((e) => e.name == 'Front squat');

    (stores.session as SampleSessionStore).data.switches.addAll([
      for (var i = 0; i < 3; i++)
        ExerciseSwitch(
          from: 'bench-press',
          to: squat.id,
          at: (stores.session as SampleSessionStore).data.now(),
        ),
    ]);

    expect(exercises.closestTo('bench-press').first, squat);
  });

  test('a new plan gets the next cover and is stored on save', () async {
    final draft = stores.plans.draftPlan(folderId: 'travel');

    expect(stores.plans.plans, hasLength(8));
    expect(draft.folderId, 'travel');
    await stores.plans.savePlan(draft);
    expect(stores.plans.plans, hasLength(9));
    await stores.plans.savePlan(draft);
    expect(stores.plans.plans, hasLength(9));
    expect(stores.plans.draftPlan().style, isNot(draft.style));
  });

  test('a new exercise is done as usual, at the best weight', () {
    PlannedExercise planned(String id) =>
        stores.plans.plannedFor(stores.exercises.byId(id)!);

    expect(
      planned('bench-press').sets.map((s) => (s.reps, s.kg)),
      List.filled(4, (8, 60)),
    );
    expect(planned('plank').sets.first.kg, 0);
    expect(planned('treadmill').sets.single.seconds, 600);
    expect(planned('treadmill').sets.single.level, 5);
  });

  test('cardio without a level is planned without one', () async {
    final walk = await stores.exercises.create(
      const OwnExerciseDraft(
        name: 'Walk',
        kind: ExerciseKind.cardio,
        logsLevel: false,
      ),
    );

    expect(stores.plans.plannedFor(walk).sets.single.level, 0);
  });

  test('plans are duplicated, deleted and restored', () async {
    final plans = stores.plans;

    final copy = await plans.duplicatePlan('push-day');
    expect(copy.name, 'Push day copy');
    expect(plans.plans[1].id, copy.id);

    final undo = await plans.deletePlan('push-day');
    expect(plans.plans.first.id, copy.id);
    await undo();
    expect(plans.plans.first.id, 'push-day');
  });

  test('folders are renamed and removed without their workouts', () async {
    final plans = stores.plans;
    final folder = await plans.createFolder('Gym');
    await plans.renameFolder(folder.id, 'Studio');
    expect(plans.folders.last.name, 'Studio');

    final undo = await plans.removeFolder('travel');
    expect(plans.plans, hasLength(8));
    expect(plans.plans.where((p) => p.folderId == 'travel'), isEmpty);
    await undo();
    expect(plans.plans.where((p) => p.folderId == 'travel'), hasLength(2));
    expect(plans.folders.first.id, 'travel');
  });

  test('every starter adds its workouts', () async {
    final empty = SampleStores(variant: SampleVariant.empty);

    for (final starter in StarterPlan.values) {
      await empty.plans.addStarter(starter);
    }

    expect(empty.plans.plans, hasLength(7));
    expect(empty.plans.plans.every((p) => p.exercises.isNotEmpty), isTrue);
  });

  test('history is corrected, rated, deleted and restored', () async {
    final history = stores.history;
    final workout = history.workouts.first;

    await history.correctSets(workout.id, workout.exercises.first.id, const [
      SetEntry.strength(reps: 1, kg: 100),
    ]);
    await history.saveMood(workout.id, mood: 5, note: 'Good');
    await history.saveMinutes(workout.id, 61);
    expect(history.workouts.first.minutes, 61);
    expect(history.workouts.first.startedAt, workout.startedAt);
    final changed = history.workouts.first;
    expect(changed.exercises.first.sets.single.kg, 100);
    expect((changed.mood, changed.note), (5, 'Good'));

    final undo = await history.delete(workout.id);
    expect(history.workouts, hasLength(50));
    await undo();
    expect(history.workouts.first.id, workout.id);
  });

  test('backup is done', () async {
    expect(await stores.backup.save(), BackupResult.done);
    expect(await stores.backup.restore(), BackupResult.done);
    final (:result, :backup) = await stores.backup.open();
    expect(result, BackupResult.done);
    expect(backup!.contents.onlyInBackup, 214);
    await (await backup.add())!();
    expect(await backup.replace(), BackupResult.done);
    await backup.close();
  });

  test('lists cannot be changed from outside', () {
    expect(stores.history.workouts.clear, throwsUnsupportedError);
    expect(stores.plans.plans.clear, throwsUnsupportedError);
    expect(stores.exercises.all.clear, throwsUnsupportedError);
  });

  test('a machine is switched, also in the running workout', () async {
    final press = stores.exercises.byId('leg-press')!;
    expect(press.loadsPlates, isTrue);
    await stores.session.startEmpty();
    await stores.session.addExercise(press);

    await stores.exercises.setLoadsPlates(press.id, false);

    expect(stores.exercises.byId(press.id)!.loadsPlates, isFalse);
    expect(
      stores.session.current!.exercises.single.exercise.loadsPlates,
      isFalse,
    );
  });

  test('an exercise is put back as it was', () async {
    final back = stores.exercises.restorerOf('lunge');
    await stores.exercises.update(
      'lunge',
      const OwnExerciseDraft(name: 'Deep lunge', main: Muscle.quads),
    );

    await back();

    expect(stores.exercises.byId('lunge')!.name, 'Lunge');
  });

  test('a plan is put back as it was, also after it is gone', () async {
    final before = stores.plans.plans.first;
    final back = stores.plans.restorerOf(before.id)!;

    await stores.plans.deletePlan(before.id);
    await back();

    expect(stores.plans.plans.first.name, before.name);
    expect(stores.plans.restorerOf('gone'), isNull);
  });

  test('a cover picture is named and its folder known', () async {
    expect(stores.plans.coverFolder, isNull);

    final name = await stores.plans.keepCoverPicture('/pictures/a.jpg');

    expect((name, stores.plans.coverFolder), ('a.jpg', '/pictures'));
  });

  test('workouts and folders change places and back', () async {
    final stores = SampleStores(now: () => DateTime(2026, 12, 22));
    List<String> loose() => [
      for (final plan in stores.plans.plans)
        if (plan.folderId == null) plan.id,
    ];
    List<String> folders() => [for (final f in stores.plans.folders) f.id];
    final before = loose();

    final undo = await stores.plans.movePlan(before.last, before: before.first);
    expect(loose(), [before.last, ...before.take(before.length - 1)]);
    await undo();
    expect(loose(), before);

    final [first, ...rest] = folders();
    final back = await stores.plans.moveFolder(first);
    expect(folders(), [...rest, first]);
    await back();
    expect(folders(), [first, ...rest]);
    await stores.plans.moveFolder(rest.last, before: first);
    expect(folders().first, rest.last);
  });

  test('switching a machine keeps the parts', () async {
    final exercises = SampleStores().exercises;
    final before = exercises.byId('lat-pulldown')!;

    await exercises.setLoadsPlates(before.id, true);

    final after = exercises.byId(before.id)!;
    expect(after.parts, before.parts);
    expect(after.alsoWorks, before.alsoWorks);
  });
}
