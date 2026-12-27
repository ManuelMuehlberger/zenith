import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout_template.dart';
import 'package:zenith/services/dao/plan_dao.dart';
import 'package:zenith/services/workout_template_service.dart';

import '../helpers/test_database.dart';

void main() {
  useTestDatabase();

  final service = WorkoutTemplateService.instance;

  // The service outlives the database of a single test.
  setUp(service.loadFolders);

  StoredPlan plan(String id, {String? folderId}) => (
    template: WorkoutTemplate(id: id, name: id, folderId: folderId),
    exercises: [
      exerciseWith([goal(8, 60)], templateId: id),
    ],
  );

  Future<List<String>> namesIn(String? folderId) async => [
    for (final (:template, exercises: _) in await service.readPlans())
      if (template.folderId == folderId) template.name,
  ];

  List<String> folderNames() => [
    for (final folder in service.folders) folder.name,
  ];

  group('folders', () {
    test('new ones go to the end of the list', () async {
      await service.createFolder('Second');
      await service.createFolder('First');
      await service.loadFolders();

      expect(folderNames(), ['Second', 'First']);
      expect(service.folders.map((folder) => folder.orderIndex), [0, 1]);
    });

    test('can be renamed', () async {
      final folder = await service.createFolder('Old');

      await service.updateFolder(folder.copyWith(name: 'New'));
      await service.loadFolders();

      expect(folderNames(), ['New']);
      expect(service.getFolderById(folder.id)!.name, 'New');
      expect(service.getFolderById('missing'), isNull);
    });

    test('change places, and workouts in and out of them', () async {
      final folder = await service.createFolder('First');
      final other = await service.createFolder('Second');
      await service.savePlans([plan('a'), plan('b', folderId: folder.id)]);
      var told = 0;
      void tell() => told++;
      service.addListener(tell);
      addTearDown(() => service.removeListener(tell));

      final back = await service.moveFolderWithUndo(
        other.id,
        before: folder.id,
      );
      await service.reloadFolders();
      expect(folderNames(), ['Second', 'First']);
      final out = await service.movePlanWithUndo(
        'a',
        folderId: folder.id,
        before: 'b',
      );
      expect(await namesIn(folder.id), ['a', 'b']);

      await out();
      await back();
      await service.reloadFolders();
      expect(folderNames(), ['First', 'Second']);
      expect(await namesIn(null), ['a']);
      expect(told, 4);
    });

    test('unreadable folders leave the list empty', () async {
      await service.createFolder('Folder');
      await dropTable('WorkoutFolder');

      await service.loadFolders();

      expect(service.folders, isEmpty);
    });
  });

  test('every change notifies once, and reading does not', () async {
    var notifications = 0;
    void count() => notifications++;
    service.addListener(count);
    addTearDown(() => service.removeListener(count));
    final folder = await service.createFolder('Folder');
    await service.savePlans([plan('a', folderId: folder.id)]);
    expect(notifications, 2);

    final changes = <Future<Object?> Function()>[
      () => service.updateFolder(folder.copyWith(name: 'New')),
      () => service.duplicatePlan('a', name: 'copy'),
      () => service.deletePlanWithUndo('a'),
      () => service.removeFolderWithUndo(folder.id),
    ];
    for (final (index, change) in changes.indexed) {
      notifications = 0;
      await change();
      expect(notifications, 1, reason: 'change $index');
    }

    notifications = 0;
    await service.loadFolders();
    await service.reloadFolders();
    await service.readPlans();
    expect(notifications, 0);
  });

  group('whole plans', () {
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

      expect(folderNames(), ['Folder']);
      expect(await namesIn(folder.id), ['a']);
    });

    test('keep the places the plans name when asked to', () async {
      await service.savePlans([plan('a'), plan('b')]);
      final first = (await service.readPlans()).first;

      await service.savePlans([
        (
          template: first.template.copyWith(orderIndex: 9),
          exercises: first.exercises,
        ),
      ], keepPlaces: true);

      expect(await namesIn(null), ['b', 'a']);
    });
  });
}
