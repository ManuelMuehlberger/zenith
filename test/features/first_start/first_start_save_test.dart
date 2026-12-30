import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/first_start/first_start_save.dart';

import 'first_start_harness.dart';

void main() {
  Future<List<FirstStartPart>> save(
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

    expect(await save(stores), [FirstStartPart.profile]);
    expect(saved.writes, isEmpty);
  });

  test('a failed part does not stop the next and each is told', () async {
    final (:stores, :saved, plans: _) = freshStores();
    saved.failing.addAll(['weight', 'plan']);

    expect(await save(stores), [
      FirstStartPart.bodyWeight,
      FirstStartPart.plan,
    ]);
    expect(saved.writes, ['profile']);
    saved.failing.remove('weight');
    expect(await save(stores), [FirstStartPart.plan]);
  });

  test('a saved profile is not written again', () async {
    final (:stores, :saved, plans: _) = freshStores();

    final failed = await saveFirstStart(
      stores,
      profile: null,
      bodyWeight: 80,
      plan: null,
    );

    expect(failed, isEmpty);
    expect(saved.writes, ['weight']);
  });

  test('skipped parts are not written', () async {
    final (:stores, :saved, plans: _) = freshStores();

    expect(await save(stores, bodyWeight: null, plan: null), isEmpty);
    expect(saved.writes, ['profile']);
  });

  test('a restore that leaves the page open has a note', () {
    String? note(BackupResult result, [bool hasProfile = false]) =>
        restoreNote(result, hasProfile: hasProfile);

    expect(note(BackupResult.done, true), isNull);
    expect(note(BackupResult.done), contains('set up your profile'));
    expect(note(BackupResult.cancelled), isNull);
    expect(note(BackupResult.tooNew), contains('newer'));
    expect(note(BackupResult.running), 'Finish your workout first');
    expect(note(BackupResult.notABackup), contains('not a Zenith'));
    expect(note(BackupResult.failed), startsWith("Couldn't"));
  });
}
