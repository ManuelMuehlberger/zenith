import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/first_start/first_start_save.dart';

import 'first_start_harness.dart';

void main() {
  Future<FirstStartPart?> save(
    AppStores stores, {
    double? bodyWeight = 80,
    StarterPlan? plan = StarterPlan.fullBody,
  }) => saveFirstStart(
    stores,
    profile: const Profile(name: 'Alex'),
    bodyWeight: bodyWeight,
    plan: plan,
  );

  test('nothing is written without a profile', () async {
    final (:stores, :saved, plans: _) = freshStores();
    saved.failing.add('profile');

    expect(await save(stores), FirstStartPart.profile);
    expect(saved.writes, isEmpty);
  });

  test('a failed part does not stop the next and the first is told', () async {
    final (:stores, :saved, plans: _) = freshStores();
    saved.failing.addAll(['weight', 'plan']);

    expect(await save(stores), FirstStartPart.bodyWeight);
    expect(saved.writes, ['profile']);
    saved.failing.remove('weight');
    expect(await save(stores), FirstStartPart.plan);
  });

  test('skipped parts are not written', () async {
    final (:stores, :saved, plans: _) = freshStores();

    expect(await save(stores, bodyWeight: null, plan: null), isNull);
    expect(saved.writes, ['profile']);
  });

  test('only a restore that did not happen has a note', () {
    expect(restoreProblem(BackupResult.done), isNull);
    expect(restoreProblem(BackupResult.cancelled), isNull);
    expect(restoreProblem(BackupResult.tooNew), contains('newer'));
    expect(restoreProblem(BackupResult.notABackup), contains('not a Zenith'));
    expect(restoreProblem(BackupResult.failed), startsWith("Couldn't"));
  });
}
