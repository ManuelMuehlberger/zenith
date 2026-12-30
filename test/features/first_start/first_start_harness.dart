import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/stores.dart';

/// Writes down what the first start saves, in order.
class Saved extends ChangeNotifier implements ProfileStore {
  final writes = <String>[];
  Profile? value;
  double? bodyWeight;

  /// What the first start begins with.
  var newProfile = const Profile(name: '');

  /// The parts that throw.
  final failing = <String>{};

  @override
  Profile? get profile => value;

  @override
  Future<void> save(Profile profile) async {
    if (failing.contains('profile')) throw StateError('profile');
    writes.add('profile');
    value = profile;
    notifyListeners();
  }

  @override
  Future<void> saveBodyWeight(double kg) async {
    if (failing.contains('weight')) throw StateError('weight');
    writes.add('weight');
    bodyWeight = kg;
  }

  @override
  Future<Undo> changeBodyWeight(DateTime day, double? kg) =>
      throw UnimplementedError();
}

class Plans extends ChangeNotifier implements PlanStore {
  @override
  String? get coverFolder => null;

  @override
  Future<String> keepCoverPicture(String path) => throw UnimplementedError();

  Plans(this.saved, this.sample);
  final Saved saved;
  final PlanStore sample;
  StarterPlan? added;

  @override
  Future<void> addStarter(StarterPlan starter) async {
    if (saved.failing.contains('plan')) throw StateError('plan');
    saved.writes.add('plan');
    added = starter;
  }

  @override
  WorkoutPlan draftPlan({String? folderId}) =>
      sample.draftPlan(folderId: folderId);

  @override
  List<WorkoutPlan> get plans => sample.plans;

  @override
  List<PlanFolder> get folders => sample.folders;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class Backup implements BackupStore {
  Backup([this.result = BackupResult.cancelled, this.throws = false]);
  final BackupResult result;
  final bool throws;
  var restores = 0;

  @override
  Future<BackupResult> restore() async {
    restores++;
    if (throws) throw StateError('restore');
    return result;
  }

  @override
  Future<BackupResult> save() async => BackupResult.done;

  @override
  Never open() => throw UnimplementedError();
}

/// The stores of a phone without a profile.
({AppStores stores, Saved saved, Plans plans}) freshStores({Backup? backup}) {
  final sample = SampleStores(variant: SampleVariant.empty);
  final saved = Saved();
  final plans = Plans(saved, sample.plans);
  return (
    stores: AppStores(
      profile: saved,
      exercises: sample.exercises,
      plans: plans,
      session: sample.session,
      history: sample.history,
      insights: sample.insights,
      backup: backup ?? Backup(),
    ),
    saved: saved,
    plans: plans,
  );
}

Future<void> tap(WidgetTester tester, Pattern label) async {
  final target = find.bySemanticsLabel(label).first;
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> enterName(WidgetTester tester, String name) async {
  await tester.enterText(find.byType(TextField), name);
  await tester.pumpAndSettle();
}

/// Answers every question up to the plan.
Future<void> toPlan(WidgetTester tester, {bool skip = false}) async {
  await tap(tester, 'Get started');
  await enterName(tester, ' Alex ');
  await tap(tester, 'Continue');
  await tap(tester, 'Male figure');
  await tap(tester, 'Continue');
  await tap(tester, skip ? 'Skip' : 'Continue');
  // The gym and the weekly goal as offered.
  await tap(tester, 'Continue');
  await tap(tester, 'Continue');
}

/// A step or card on its own, scrolling, the width of a phone.
Widget scrolling(Widget child) => SingleChildScrollView(
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: child,
  ),
);
