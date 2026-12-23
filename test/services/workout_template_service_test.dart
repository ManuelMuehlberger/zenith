import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout_folder.dart';
import 'package:zenith/models/workout_template.dart';
import 'package:zenith/services/dao/plan_dao.dart';
import 'package:zenith/services/workout_template_service.dart';

import '../helpers/test_database.dart';

void main() {
  useTestDatabase();

  final service = WorkoutTemplateService.instance;

  // The service outlives the database of a single test.
  setUp(service.loadFolders);

  Future<WorkoutTemplate> template(String name, [String? folderId]) =>
      service.createWorkoutTemplate(name: name, folderId: folderId);

  Future<List<String>> namesIn(String? folderId) async => [
    for (final template in await service.getTemplatesInFolder(folderId))
      template.name,
  ];

  List<String> foldersIn(String? parentId) => [
    for (final folder in service.getFoldersInParentSync(parentId)) folder.name,
  ];

  group('templates', () {
    test('are stored with every field', () async {
      final folder = await service.createFolder('Folder');

      final created = await service.createWorkoutTemplate(
        name: 'Push',
        description: 'Chest',
        iconCodePoint: 1,
        colorValue: 2,
        folderId: folder.id,
        notes: 'Slow',
      );

      final stored = (await service.getWorkoutTemplateById(created.id))!;
      // The cover is given when the template is stored.
      final expected = created.copyWith(
        coverStyle: 'mosaic',
        coverColor: 'orange',
      );
      expect(stored.toMap(), expected.toMap());
      expect(await service.getWorkoutTemplateById('missing'), isNull);
    });

    test('can be renamed', () async {
      final created = await template('Push');

      await service.updateWorkoutTemplate(created.copyWith(name: 'Pull'));

      expect(await namesIn(null), ['Pull']);
    });

    test('a new one goes to the end, also after reordering', () async {
      await template('A');
      await template('B');
      await service.reorderTemplatesInFolder(null, 0, 1);
      expect(await namesIn(null), ['B', 'A']);

      await template('C');

      expect(await namesIn(null), ['B', 'A', 'C']);
    });

    test('a new one goes to the end after a deletion', () async {
      final first = await template('A');
      await template('B');
      await template('C');
      await service.deleteWorkoutTemplate(first.id);

      await template('D');

      expect(await namesIn(null), ['B', 'C', 'D']);
    });

    test('a moved one goes to the end of the other folder', () async {
      final folder = await service.createFolder('Folder');
      await template('In folder', folder.id);
      final moved = await template('Moved');

      await service.moveTemplateToFolder(moved.id, folder.id);

      expect(await namesIn(folder.id), ['In folder', 'Moved']);
      expect(await service.getTemplateCountByFolder(), {folder.id: 2});
      await expectLater(
        service.moveTemplateToFolder('missing', null),
        throwsException,
      );
    });

    test('reordering ignores positions that do not exist', () async {
      await template('A');
      await template('B');

      await service.reorderTemplatesInFolder(null, 0, 2);
      await service.reorderTemplatesInFolder(null, -1, 0);

      expect(await namesIn(null), ['A', 'B']);
    });
  });

  group('exercises of a template', () {
    test('are numbered, linked to the template and stay in order', () async {
      final push = await template('Push');

      await service.saveTemplateExercises(push.id, [
        exerciseWith([goal(8, 40), goal(6, 45)], slug: 'overhead-press'),
        exerciseWith([done(10, 20)], slug: 'pull-up', workoutId: 'workout'),
      ]);

      final [first, second] = await service.getTemplateExercises(push.id);
      expect((first.exerciseSlug, first.orderIndex), ('overhead-press', 0));
      expect((second.exerciseSlug, second.orderIndex), ('pull-up', 1));
      expect((second.workoutTemplateId, second.workoutId), (push.id, null));
      expect(first.sets.map((s) => (s.setIndex, s.targetWeight)), [
        (0, 40.0),
        (1, 45.0),
      ]);
      expect(second.sets.single.isCompleted, isFalse);
      expect(second.sets.single.actualReps, isNull);
    });

    test('saving again or deleting leaves no old rows behind', () async {
      final push = await template('Push');
      final other = await template('Other');
      final exercises = [
        exerciseWith([goal(8, 40), goal(6, 45)]),
      ];
      await service.saveTemplateExercises(other.id, exercises);

      await service.saveTemplateExercises(push.id, exercises);
      await service.saveTemplateExercises(push.id, exercises);
      expect(await countRows('WorkoutExercise'), 2);
      expect(await countRows('WorkoutSet'), 4);

      await service.deleteWorkoutTemplate(push.id);
      expect(await countRows('WorkoutExercise'), 1);
      expect(await countRows('WorkoutSet'), 2);
      expect(await service.getTemplateExercises(other.id), hasLength(1));
    });

    test('a failed save keeps the previous exercises', () async {
      final push = await template('Push');
      await service.saveTemplateExercises(push.id, [
        exerciseWith([goal(8, 40)]),
      ]);
      await failWritesTo('WorkoutSet');

      await expectLater(
        service.saveTemplateExercises(push.id, [
          exerciseWith([goal(1, 1)], slug: 'squat'),
        ]),
        throwsException,
      );

      final kept = (await service.getTemplateExercises(push.id)).single;
      expect(kept.exerciseSlug, 'bench-press');
      expect(kept.sets.single.targetWeight, 40);
    });
  });

  group('folders', () {
    late WorkoutFolder root;

    setUp(() async {
      root = await service.createFolder('Root');
    });

    /// Reads what is stored, not what the service remembers.
    Future<void> reload() => service.loadFolders();

    test('cannot be created inside another', () async {
      await expectLater(
        service.createFolder('Child', parentFolderId: root.id),
        throwsStateError,
      );
      await expectLater(
        service.createFolder('Lost', parentFolderId: 'missing'),
        throwsStateError,
      );
      await reload();

      expect(await countRows('WorkoutFolder'), 1);
      expect(service.getFolderPathSync(root.id).map((f) => f.name), ['Root']);
      expect(service.getFolderById('missing'), isNull);
    });

    test('can be renamed', () async {
      await service.updateFolder(root.copyWith(name: 'New'));
      await reload();

      expect(foldersIn(null), ['New']);
    });

    test('are reordered', () async {
      await service.createFolder('Second');
      await service.createFolder('Third');

      await service.reorderFoldersInParent(null, 2, 0);
      await service.reorderFoldersInParent(null, 0, 3);
      await reload();

      expect(foldersIn(null), ['Third', 'Root', 'Second']);
    });

    test('cannot be moved into another', () async {
      final other = await service.createFolder('Other');

      for (final parent in [root.id, other.id, 'missing']) {
        expect(service.canMoveFolderToParentSync(root.id, parent), isFalse);
        await expectLater(
          service.moveFolderToParent(root.id, parent),
          throwsStateError,
        );
      }
      expect(service.canMoveFolderToParentSync(root.id, null), isTrue);
      await service.moveFolderToParent(root.id, null);
      await reload();

      expect(foldersIn(null), ['Other', 'Root']);
    });

    test('a deleted one puts its templates at the end of the list', () async {
      await template('First');
      await template('Second');
      await template('Inside', root.id);
      await service.createFolder('Kept');

      await service.deleteFolder(root.id);
      await reload();

      expect(foldersIn(null), ['Kept']);
      expect(await countRows('WorkoutFolder'), 1);
      expect(await namesIn(null), ['First', 'Second', 'Inside']);
    });

    test('unreadable folders leave the list empty', () async {
      await dropTable('WorkoutFolder');

      await reload();

      expect(service.folders, isEmpty);
    });
  });

  test('clearing removes folders, templates and their sets', () async {
    final folder = await service.createFolder('Folder');
    final push = await template('Push', folder.id);
    await service.saveTemplateExercises(push.id, [
      exerciseWith([goal(8, 40)]),
    ]);

    await service.clearUserTemplatesAndFolders();

    expect(service.folders, isEmpty);
    for (final table in [
      'WorkoutFolder',
      'WorkoutTemplate',
      'WorkoutExercise',
      'WorkoutSet',
    ]) {
      expect(await countRows(table), 0, reason: table);
    }
  });

  test('every change notifies once, and reading does not', () async {
    var notifications = 0;
    void count() => notifications++;
    service.addListener(count);
    addTearDown(() => service.removeListener(count));
    final folder = await service.createFolder('Folder');
    final other = await service.createFolder('Other');
    final push = await template('Push');
    await template('Pull');
    expect(notifications, 4);

    final changes = <Future<void> Function()>[
      () => service.updateWorkoutTemplate(push.copyWith(name: 'New')),
      () => service.saveTemplateExercises(push.id, const []),
      () => service.reorderTemplatesInFolder(null, 0, 1),
      () => service.moveTemplateToFolder(push.id, folder.id),
      () => service.updateFolder(folder.copyWith(name: 'New')),
      () => service.reorderFoldersInParent(null, 0, 1),
      () => service.moveFolderToParent(other.id, null),
      () => service.deleteFolder(folder.id),
      () => service.deleteWorkoutTemplate(push.id),
      service.clearUserTemplatesAndFolders,
    ];
    for (final (index, change) in changes.indexed) {
      notifications = 0;
      await change();
      expect(notifications, 1, reason: 'change $index');
    }

    notifications = 0;
    await service.loadFolders();
    await service.getAllWorkoutTemplates();
    expect(notifications, 0);
  });

  group('whole plans', () {
    StoredPlan plan(String id, {String? folderId}) => (
      template: WorkoutTemplate(id: id, name: id, folderId: folderId),
      exercises: [
        exerciseWith([goal(8, 60)], templateId: id),
      ],
    );

    Future<List<String>> ids() async => [
      for (final stored in await service.readPlans()) stored.template.id,
    ];

    test('are saved, duplicated, deleted and brought back', () async {
      await service.savePlans([plan('a'), plan('b')]);
      var told = 0;
      void count() => told++;
      service.addListener(count);
      addTearDown(() => service.removeListener(count));

      final copy = await service.duplicatePlan('a', name: 'a copy');
      final undo = await service.deletePlanWithUndo('a');
      expect(await ids(), [copy, 'b']);
      await undo();

      expect(await ids(), ['a', copy, 'b']);
      expect(told, 3);
    });

    test('move out of a removed folder and back', () async {
      final folder = await service.createFolder('Folder');
      await service.savePlans([plan('a', folderId: folder.id)]);

      final undo = await service.removeFolderWithUndo(folder.id);
      expect(service.folders, isEmpty);
      expect(await namesIn(null), ['a']);
      await undo();
      await service.reloadFolders();

      expect(foldersIn(null), ['Folder']);
      expect(await namesIn(folder.id), ['a']);
    });
  });
}
