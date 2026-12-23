import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/workout_template_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final service = WorkoutTemplateService.instance;
  late Directory documents;
  var notifications = 0;
  void count() => notifications++;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    documents = Directory.systemTemp.createTempSync('zenith_templates');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => documents.path,
        );
  });

  tearDownAll(() async {
    await DatabaseHelper().close();
    documents.deleteSync(recursive: true);
  });

  Future<void> expectOneNotification(Future<void> Function() change) async {
    notifications = 0;
    await change();
    expect(notifications, 1);
  }

  test('every change notifies listeners once, and reading does not', () async {
    service.addListener(count);
    addTearDown(() => service.removeListener(count));

    final folder = await service.createFolder('Folder');
    final other = await service.createFolder('Other');
    final template = await service.createWorkoutTemplate(name: 'A');
    await service.createWorkoutTemplate(name: 'B');
    expect(notifications, 4);

    await expectOneNotification(
      () => service.updateWorkoutTemplate(template.copyWith(name: 'C')),
    );
    await expectOneNotification(() => service.markTemplateAsUsed(template.id));
    await expectOneNotification(() => service.duplicateTemplate(template.id));
    await expectOneNotification(
      () => service.saveTemplateExercises(template.id, const []),
    );
    await expectOneNotification(
      () => service.reorderTemplatesInFolder(null, 0, 2),
    );
    await expectOneNotification(
      () => service.moveTemplateToFolder(template.id, folder.id),
    );
    await expectOneNotification(
      () => service.updateFolder(folder.copyWith(name: 'Renamed')),
    );
    await expectOneNotification(() => service.reorderFolders(0, 1));
    await expectOneNotification(
      () => service.moveFolderToParent(other.id, folder.id),
    );
    await expectOneNotification(() => service.deleteFolder(folder.id));
    await expectOneNotification(
      () => service.deleteWorkoutTemplate(template.id),
    );
    await expectOneNotification(service.clearUserTemplatesAndFolders);

    notifications = 0;
    await service.loadFolders();
    await service.getAllWorkoutTemplates();
    expect(notifications, 0);
  });
}
