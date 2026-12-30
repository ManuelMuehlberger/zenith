import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';

/// What could not be saved at the end of the first start.
// policy: allow-public-api result of saveFirstStart.
enum FirstStartPart {
  profile("Couldn't save your profile"),
  bodyWeight("Couldn't save your body weight"),
  plan("Couldn't add the workouts");

  const FirstStartPart(this.problem);
  final String problem;
}

/// Saves the profile first, then the body weight, then the picked workouts,
/// and returns the parts that failed. Nothing is written without a profile,
/// which is null when it is saved already. The other two do not depend on each
/// other.
// policy: allow-public-api the writing of the first start page.
Future<List<FirstStartPart>> saveFirstStart(
  AppStores stores, {
  required Profile? profile,
  required double? bodyWeight,
  required StarterPlan? plan,
}) async {
  Future<bool> tried(Future<void> Function() write) async {
    try {
      await write();
      return true;
    } catch (_) {
      return false;
    }
  }

  if (profile != null && !await tried(() => stores.profile.save(profile))) {
    return const [FirstStartPart.profile];
  }
  return [
    if (bodyWeight != null &&
        !await tried(() => stores.profile.saveBodyWeight(bodyWeight)))
      FirstStartPart.bodyWeight,
    if (plan != null && !await tried(() => stores.plans.addStarter(plan)))
      FirstStartPart.plan,
  ];
}

/// The note after a restore on the first page, or null where none is needed.
/// With a profile the app leaves that page and needs no words.
// policy: allow-public-api the wording of a restore on the first page.
String? restoreNote(BackupResult result, {required bool hasProfile}) =>
    switch (result) {
      BackupResult.done when !hasProfile =>
        'Backup restored. Now set up your profile.',
      BackupResult.done || BackupResult.cancelled => null,
      BackupResult.notABackup => 'This is not a Zenith backup',
      BackupResult.tooNew => 'This backup is from a newer version',
      BackupResult.running => 'Finish your workout first',
      BackupResult.failed => "Couldn't restore the backup",
    };
