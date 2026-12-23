import 'dart:io';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/constants/app_constants.dart';
import 'package:zenith/models/user_data.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/services/debug_data_service.dart';
import 'package:zenith/services/exercise_service.dart';
import 'package:zenith/services/live_workout_notification_service.dart';
import 'package:zenith/services/user_service.dart';
import 'package:zenith/services/workout_service.dart';
import 'package:zenith/services/workout_session_service.dart';

late Directory docs;

class NoNotifications implements NotificationServiceAPI {
  @override
  bool get isServiceRunning => false;
  @override
  Future<void> initialize() async {}
  @override
  void setNextSetCallback(Function() callback) {}
  @override
  Future<void> startService(Workout s, int a, int b) async {}
  @override
  Future<void> updateNotification(Workout s, int a, int b) async {}
  @override
  Future<void> stopService() async {}
  @override
  Future<void> restartServiceIfNeeded(Workout? s, int a, int b) async {}
}

const _emojiFamily = 'Apple Color Emoji';

Future<ByteData> _bytes(File file) async =>
    ByteData.sublistView(await file.readAsBytes());

/// The app theme with its fonts spelled out for the test engine, which does not
/// fall back to system fonts.
///
/// Emoji need a named fallback. Button styles name no family, which means the
/// system font on a device but solid blocks here.
ThemeData withTestFonts(ThemeData theme) {
  ButtonStyle? named(ButtonStyle? style) {
    final text = style?.textStyle?.resolve(const {});
    return style?.copyWith(
      textStyle: WidgetStatePropertyAll(
        text?.copyWith(
          fontFamily: 'Roboto',
          fontFamilyFallback: [_emojiFamily],
        ),
      ),
    );
  }

  return theme.copyWith(
    textTheme: theme.textTheme.apply(fontFamilyFallback: [_emojiFamily]),
    textButtonTheme: TextButtonThemeData(
      style: named(theme.textButtonTheme.style),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: named(theme.filledButtonTheme.style),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: named(theme.elevatedButtonTheme.style),
    ),
  );
}

Future<void> loadFonts() async {
  // `flutter test` sets FLUTTER_ROOT, so this works with any installation.
  final base =
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  final roboto = FontLoader('Roboto');
  for (final weight in ['Regular', 'Medium', 'Bold', 'Black']) {
    roboto.addFont(_bytes(File('$base/Roboto-$weight.ttf')));
  }
  await roboto.load();
  for (final (fam, asset) in [
    ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    (
      'packages/cupertino_icons/CupertinoIcons',
      'packages/cupertino_icons/assets/CupertinoIcons.ttf',
    ),
  ]) {
    await (FontLoader(fam)..addFont(rootBundle.load(asset))).load();
  }
  // Emoji are drawn from the macOS font. Elsewhere they stay empty boxes.
  final emoji = File('/System/Library/Fonts/Apple Color Emoji.ttc');
  if (emoji.existsSync()) {
    await (FontLoader(_emojiFamily)..addFont(_bytes(emoji))).load();
  }
}

Future<void> boot({bool seed = true, Units units = Units.metric}) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  docs = Directory.systemTemp.createTempSync('zenith_screens');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (c) async => docs.path,
      );
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  WorkoutSessionService.instance.notificationService = NoNotifications();
  await loadFonts();
  await UserService.instance.saveUserProfile(
    UserData(
      name: 'Alex',
      birthdate: DateTime(1992, 4, 2),
      units: units,
      weightHistory: [WeightEntry(timestamp: DateTime.now(), value: 78.5)],
      createdAt: DateTime.now(),
      theme: 'system',
    ),
  );
  await ExerciseService.instance.loadExercises();
  if (seed) {
    DebugDataService.instance.random = Random(7);
    DebugDataService.instance.weeksToGenerate = 30;
    await DebugDataService.instance.generateDebugData();
  }
  await UserService.instance.loadUserProfile();
  await WorkoutService.instance.loadData();
}

Future<void> settle(WidgetTester t, {int rounds = 14}) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await t.pump(const Duration(milliseconds: 200));
  }
}
