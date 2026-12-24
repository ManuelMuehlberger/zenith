import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:zenith/data/exercise_pictures.dart';
import 'package:zenith/services/app_startup_service.dart';
import 'package:zenith/services/database_helper.dart';

import '../helpers/pictures.dart';
import '../helpers/test_database.dart';

void main() {
  useTestDatabase();

  group('AppStartupService', () {
    test('prepares the stored files before they are read', () async {
      final documents = (await getApplicationDocumentsDirectory()).path;
      final path = await DatabaseHelper().databasePath;
      await AppStartupService.instance.prepareData();
      expect(File(path).existsSync(), isFalse);

      final db = await DatabaseHelper().database;
      await db.insert('UserData', {
        'id': 'me',
        'name': 'Sam',
        'createdAt': '2026-01-01',
      });
      File(path).copySync('$path.backup');
      File('$documents/${ExercisePictures.cleanedMark}').deleteSync();
      final picture = File('$documents/${ExercisePictures.folder}/a.jpg')
        ..createSync(recursive: true)
        ..writeAsBytesSync(jpegWithPlace());

      await AppStartupService.instance.prepareData();

      expect(File('$path.backup').existsSync(), isFalse);
      expect(File('$path.good').existsSync(), isTrue);
      expect(tellsThePlace(picture.readAsBytesSync()), isFalse);
    });

    test('removes covers that no workout or draft shows', () async {
      final documents = (await getApplicationDocumentsDirectory()).path;
      File cover(String name) =>
          File('$documents/${ExercisePictures.folder}/$name')
            ..createSync(recursive: true);
      final db = await DatabaseHelper().database;
      await db.insert('WorkoutTemplate', {
        'id': 't',
        'name': 'Push',
        'coverImage': 'cover_plan.jpg',
      });
      await db.insert('Workout', {
        'id': 'w',
        'name': 'Push',
        'status': 2,
        'coverImage': 'cover_past.jpg',
      });
      await db.insert('PlanDraft', {
        'planId': 't',
        'content': '{"coverImage":"cover_draft.jpg"}',
        'changedAt': '2026-01-01',
      });
      final kept = [
        for (final name in ['plan', 'past', 'draft']) cover('cover_$name.jpg'),
        cover('exercise.jpg'),
      ];
      final unused = cover('cover_unused.jpg');

      // Without a profile the data may be gone, so nothing is removed.
      await AppStartupService.instance.prepareData();
      expect(unused.existsSync(), isTrue);

      await (await DatabaseHelper().database).insert('UserData', {
        'id': 'me',
        'name': 'Sam',
        'createdAt': '2026-01-01',
      });
      await AppStartupService.instance.prepareData();

      expect(unused.existsSync(), isFalse);
      expect([
        for (final file in kept) file.existsSync(),
      ], everyElement(isTrue));
    });

    test('prepares notifications, also when they are unavailable', () async {
      var callbacks = 0;
      final service = AppStartupService(
        initializeNotifications: () async => throw StateError('denied'),
        initializeNotificationCallback: () => callbacks++,
      );

      await service.initializeNotifications();

      expect(callbacks, 1);
    });

    test('there is one instance', () {
      expect(AppStartupService.instance, same(AppStartupService.instance));
    });

    test('registers the notification action after the setup', () async {
      final steps = <String>[];
      final service = AppStartupService(
        initializeNotifications: () async => steps.add('notifications'),
        initializeNotificationCallback: () => steps.add('callback'),
      );

      await service.initializeNotifications();

      expect(steps, ['notifications', 'callback']);
    });
  });
}
