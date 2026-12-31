import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/backup_contents.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/profile/profile_page.dart';

import '../../helpers/redesign_checks.dart';

/// All rows are built at this height, so that each one can be tapped.
const tallSize = Size(390, 1240);
const smallSize = Size(360, 780);

SampleStores sampleStores([SampleVariant variant = SampleVariant.full]) =>
    SampleStores(variant: variant, now: () => DateTime(2026, 12, 22, 18));

/// A profile store whose writes can be held back or made to fail.
class TestProfileStore extends ChangeNotifier implements ProfileStore {
  @override
  Profile? profile = const Profile(name: 'Alex');

  @override
  Profile get newProfile => const Profile(name: '');

  /// Every profile that was stored, in order.
  final saved = <Profile>[];

  /// While set, writes wait for it.
  Completer<void>? gate;
  var fails = false;

  @override
  Future<void> save(Profile value) async {
    await gate?.future;
    if (fails) throw StateError('no space');
    saved.add(value);
    profile = value;
    notifyListeners();
  }

  @override
  Future<void> saveBodyWeight(double kg) async {}

  @override
  Future<Undo> changeBodyWeight(DateTime day, double? kg) async => () async {};
}

/// A picked backup that keeps what was asked of it.
class TestOpenBackup implements OpenBackup {
  @override
  BackupContents contents = const BackupContents(
    onlyInBackup: 214,
    onlyOnPhone: 38,
    bodyWeights: 31,
  );

  /// The numbers after the data changed once, while the sheet was open.
  BackupContents? changed;
  var replaced = BackupResult.done;
  var addThrows = false;
  var undoThrows = false;
  var adds = 0;
  var replaces = 0;
  var undos = 0;
  var closes = 0;

  @override
  Future<Undo?> add() async {
    adds++;
    if (addThrows) throw StateError('broken');
    if (changed case final now?) {
      contents = now;
      changed = null;
      return null;
    }
    return () async {
      undos++;
      if (undoThrows) throw StateError('broken');
    };
  }

  @override
  Future<BackupResult> replace() async {
    replaces++;
    return replaced;
  }

  @override
  Future<void> close() async => closes++;
}

class TestBackupStore implements BackupStore {
  var result = BackupResult.done;

  /// While set, both commands wait for it instead of returning [result].
  Completer<BackupResult>? pending;
  var throws = false;
  var saves = 0;
  var restores = 0;
  var opens = 0;

  /// What [open] gives with [BackupResult.done].
  final opened = TestOpenBackup();

  Future<BackupResult> _answer() async {
    if (throws) throw StateError('broken');
    return pending?.future ?? result;
  }

  @override
  Future<BackupResult> save() {
    saves++;
    return _answer();
  }

  @override
  Future<BackupResult> restore() {
    restores++;
    return _answer();
  }

  @override
  Future<({BackupResult result, OpenBackup? backup})> open() async {
    opens++;
    final result = await _answer();
    return (
      result: result,
      backup: result == BackupResult.done ? opened : null,
    );
  }
}

class TestHealthStore extends ChangeNotifier implements HealthStore {
  TestHealthStore({this.name = 'Apple Health'});

  @override
  final String name;
  @override
  var isAvailable = true;
  @override
  var isOn = false;
  @override
  HealthIssue? issue;
  @override
  var ownWeights = 0;
  @override
  var hasRead = false;

  /// What the person allows.
  var allows = true;

  /// The answers of [turnOn] so far: whether older weights go along.
  final asked = <bool>[];

  /// While set, the system is still asking.
  Completer<void>? gate;
  var opened = 0;

  void change(void Function() change) {
    change();
    notifyListeners();
  }

  @override
  Future<bool> turnOn({required bool withOlder}) async {
    asked.add(withOlder);
    await gate?.future;
    change(() {
      isOn = allows;
      issue = allows ? null : HealthIssue.refused;
    });
    return allows;
  }

  @override
  Future<void> turnOff() async => change(() => isOn = false);

  @override
  Future<void> sync() async {}

  @override
  Future<bool> openSettings() async => ++opened > 0;
}

/// The sample stores with another profile, backup or health store.
AppStores storesWith({
  ProfileStore? profile,
  BackupStore? backup,
  HealthStore? health,
  AutoBackupStore? autoBackup,
}) {
  final sample = sampleStores();
  return AppStores(
    profile: profile ?? sample.profile,
    exercises: sample.exercises,
    plans: sample.plans,
    session: sample.session,
    history: sample.history,
    insights: sample.insights,
    backup: backup ?? sample.backup,
    health: health,
    phone: sample.phone,
    autoBackup: autoBackup,
    now: sample.now,
  );
}

Future<void> pumpProfile(
  WidgetTester tester, [
  AppStores? stores,
  Size size = tallSize,
  double textScale = 1,
  bool calm = false,
]) async {
  await pumpZ(
    tester,
    const ProfilePage(),
    stores: stores ?? sampleStores(),
    size: size,
    textScale: textScale,
    calm: calm,
  );
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Pattern label) async {
  final found = find.bySemanticsLabel(label).first;
  await tester.ensureVisible(found);
  await tester.pumpAndSettle();
  await tester.tap(found);
  await tester.pumpAndSettle();
}

/// Scrolls the page down until the row is built, then taps it.
Future<void> scrollAndTap(WidgetTester tester, String text) async {
  await tester.scrollUntilVisible(
    find.text(text),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

/// Lets the note leave, so that no timer is left over.
Future<void> passNote(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pump();
}
