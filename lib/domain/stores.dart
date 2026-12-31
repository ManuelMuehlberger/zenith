import 'package:flutter/foundation.dart';

import 'appearance.dart';
import 'auto_backup.dart';
import 'backup_contents.dart';
import 'exercise.dart';
import 'history.dart';
import 'insights.dart';
import 'lighter.dart';
import 'muscle.dart';
import 'plan.dart';
import 'plan_trace.dart';
import 'profile.dart';
import 'session.dart';
import 'set_drafts.dart';
import 'similarity.dart';
import 'still_on.dart';
import 'strength_rings.dart';

/// Takes a deletion back. Every deleting command returns one.
typedef Undo = Future<void> Function();

abstract interface class ProfileStore implements Listenable {
  /// Null until the first start is finished.
  Profile? get profile;

  /// What the first start begins with, without a name: the usual settings, and
  /// the gym that is stored already, as after a restore without a profile.
  Profile get newProfile;
  Future<void> save(Profile profile);

  /// One entry per day. Saving again on the same day replaces it.
  Future<void> saveBodyWeight(double kg);

  /// Gives a past [day] another weight, or none with null.
  Future<Undo> changeBodyWeight(DateTime day, double? kg);
}

abstract interface class ExerciseStore implements Listenable {
  /// Most used first, then by name. Without deleted exercises.
  List<ExerciseInfo> get all;
  ExerciseInfo? byId(String id);
  List<ExerciseInfo> search(
    String text, {
    Equipment? equipment,
    Muscle? muscle,
    bool cardioOnly = false,
  });

  /// Every other exercise, the one that replaces [id] best first, see
  /// [rankedBySimilarity].
  List<ExerciseInfo> closestTo(String id);
  bool isNameTaken(String name);
  Future<ExerciseInfo> create(OwnExerciseDraft draft);
  Future<void> update(String id, OwnExerciseDraft draft);

  /// Puts the own exercise [id] back as it is now, with its picture.
  Undo restorerOf(String id);

  /// Deletes an own exercise and takes it out of all plans. Workouts keep it,
  /// also a running one. The result puts everything back.
  Future<Undo> delete(String id);

  /// The deleted own exercises.
  List<ExerciseInfo> get deleted;

  /// Brings a deleted exercise back to the list, not into the plans.
  Future<void> bringBack(String id);
  Future<void> setLoadsPlates(String id, bool value);
}

/// A workout that got changes from [PlanStore.storeUnsaved].
typedef TakenOver = ({String name, bool isNew, Undo undo});

abstract interface class PlanStore implements Listenable {
  List<WorkoutPlan> get plans;
  List<PlanFolder> get folders;

  /// An empty plan with the next cover style and colour. Not stored until the
  /// first [savePlan].
  WorkoutPlan draftPlan({String? folderId});

  /// Default sets, reps, rest and the last best weight for a new exercise.
  PlannedExercise plannedFor(ExerciseInfo exercise);
  Future<void> savePlan(WorkoutPlan plan);

  /// Where the own cover pictures lie, null when there are none.
  String? get coverFolder;

  /// Keeps a copy of the picture at [path] for a cover and returns its name.
  Future<String> keepCoverPicture(String path);
  Future<WorkoutPlan> duplicatePlan(String id);
  Future<Undo> deletePlan(String id);
  Future<void> addStarter(StarterPlan starter);
  Future<PlanFolder> createFolder(String name);
  Future<void> renameFolder(String id, String name);

  /// The workouts inside move out of the folder. They are not deleted.
  Future<Undo> removeFolder(String id);

  /// Puts the workout [id] into the folder [folderId], or outside of all
  /// folders without one. It goes before the workout [before], or to the end.
  Future<Undo> movePlan(String id, {String? folderId, String? before});

  /// Puts the folder [id] before the folder [before], or to the end.
  Future<Undo> moveFolder(String id, {String? before});

  /// Puts the workout [id] back as it is now, with everything that is stored
  /// of it. Null for one that is not stored.
  Undo? restorerOf(String id);

  /// Stores what an earlier version kept as unsaved changes of the workout
  /// page, and forgets it. Null when there was nothing new. Throws if it
  /// cannot be stored, then it stays for the next start.
  Future<TakenOver?> storeUnsaved();
}

/// Where a tap on the live card leads.
enum LiveTarget { workout, finish, addExercise }

abstract interface class SessionStore implements Listenable {
  RunningWorkout? get current;

  /// What the running workout keeps of the plan it was started from. Null
  /// without a plan, and for a workout an earlier version started.
  PlanTrace? get trace;

  /// The offer to start lighter after a break. Null without a break, without a
  /// weight and from the first logged set on. What was chosen holds on.
  Lighter? get lighter;

  /// Chooses how much less to lift today, one of [lighterChoices]. A weight
  /// entered by hand stays.
  Future<void> chooseLighter(int percent);

  /// Takes over what was tapped on the live card while the app was away. Await
  /// it before deciding anything about [current] when the app comes back.
  /// Throws if something could not be stored. It is kept and tried again, and
  /// [current] is behind until then.
  Future<void> catchUp();

  /// Since when nothing happened in the workout, see [quietSince]. Null without
  /// a workout.
  QuietTime? get quiet;

  /// Answers "Still training?": a new quiet time starts now.
  Future<void> keepGoing();

  /// The app asked about the quiet time that started at [since]. It does not
  /// ask about it again.
  Future<void> markAsked(DateTime since);

  /// Null when no rest is running. Kept for 10 seconds after it ended.
  RestTimer? get rest;

  /// The set that [rest] follows, see [exerciseOfRest].
  String? get restSetId;

  /// The cardio clock that runs, null while all of them stand.
  CardioClock? get cardio;

  /// The clock of an exercise, running or paused. Null before its first start
  /// and once its set is logged.
  CardioClock? cardioOf(String exerciseId);

  /// Throws StateError while another workout is running.
  Future<void> start(WorkoutPlan plan);
  Future<void> startEmpty();
  Future<void> repeat(PastWorkout workout);

  Future<void> selectExercise(String exerciseId);

  /// Logs the first open set, starts the rest and moves on when it was the
  /// last one.
  Future<void> logSet(String exerciseId, SetEntry entry);
  Future<void> correctSet(String exerciseId, String setId, SetEntry entry);

  /// One more set of [kind], at [placeOfAddedSet]. A normal one is like the last
  /// normal one. A warm-up or wind-down starts as the same one did last time,
  /// else like the last of its kind, else like the last normal set.
  Future<void> addSet(String exerciseId, {SetKind kind = SetKind.normal});

  /// Takes out the set [setId], logged or not, without it [removableSet]. The
  /// only set of an exercise stays. A break ends with the set it follows, and
  /// when no set is open anymore.
  Future<Undo> removeSet(String exerciseId, {String? setId});

  /// Changes a set that is not logged: what it starts with. It no longer takes
  /// over a logged weight. For a logged one there is [correctSet]. Cardio sets
  /// stay as they are.
  Future<void> changeSet(String exerciseId, String setId, SetEntry entry);

  /// Changes the kind of a set, logged or not. It keeps its place and values.
  Future<void> setKind(String exerciseId, String setId, SetKind kind);
  Future<void> addExercise(ExerciseInfo exercise);
  Future<void> swapExercise(String exerciseId, ExerciseInfo replacement);
  Future<Undo> removeExercise(String exerciseId);

  /// To the place [to] among all exercises. Finished ones stay above. The first
  /// unfinished place is the lowest [to]. Moved above the current exercise, it
  /// becomes the current one.
  Future<void> moveExercise(String exerciseId, int to);

  /// The plates of one side as they were tapped, in the shown unit. Null when
  /// nothing was tapped. Kept in memory until the workout ends.
  List<double>? platesOf(String exerciseId);
  void keepPlates(String exerciseId, List<double>? plates);

  /// What was changed for [set] and not logged yet, see [SetDrafts]. Kept until
  /// the workout ends, for a set that is not logged also over a restart. Null
  /// forgets it. Notifies nobody.
  SetEntry? draftOf(SessionSet set);
  void keepDraft(SessionSet set, SetEntry? entry);

  void extendRest([int seconds = 30]);
  void skipRest();

  /// Pauses the clock of another exercise, which keeps its time.
  Future<void> startCardio(String exerciseId);
  Future<void> pauseCardio();

  /// What would be saved now. Logged sets only.
  PastWorkout preview({int? minutes});
  Future<PastWorkout> finish(FinishDetails details);
  Future<void> discard();
}

abstract interface class HistoryStore implements Listenable {
  /// Newest first.
  List<PastWorkout> get workouts;
  Future<void> correctSets(
    String workoutId,
    String pastExerciseId,
    List<SetEntry> sets,
  );
  Future<void> saveMood(String workoutId, {int? mood, String note = ''});

  /// Keeps the start and ends the workout [minutes] after it.
  Future<void> saveMinutes(String workoutId, int minutes);
  Future<Undo> delete(String workoutId);
}

/// Pure reads over the history. Notifies when any of its sources changed.
abstract interface class InsightsReader implements Listenable {
  VolumeReport volume(
    Timeframe frame, {
    VolumeUnit unit = VolumeUnit.reps,
    Muscle? muscle,

    /// Narrows [muscle] to one of its parts.
    MusclePart? part,

    /// 0 is the oldest block of the graph. Null means the whole timeframe.
    int? block,
  });
  StrengthReport strength(Timeframe frame, {Muscle? muscle});

  /// The growth rings of the last 7 days (ST12).
  StrengthRings rings();
  ExerciseReport exercise(String exerciseId, Timeframe frame);
  BodyWeightReport bodyWeight(Timeframe frame);
  LifetimeReport lifetime();
  WorkoutTimeReport workoutTime();
  WorkoutSummary summary(PastWorkout workout);
  List<WorkoutSuggestion> suggestions();
  AchievementReport achievements();

  /// The heaviest weight of an exercise in saved workouts. Null when it was
  /// never done.
  ExerciseBest? bestOf(String exerciseId);

  /// Every moment that may be gold, oldest first (CO7).
  List<GoldMoment> goldMoments();

  /// The great jump of a workout that is not saved yet, with its set as
  /// indexes into it, see [greatJumpOf].
  ({GoldMoment moment, int exercise, int set})? jumpOf(PastWorkout workout);

  /// Every time the workout of this plan was done, also of a deleted plan.
  /// Null if it never was.
  WorkoutProgress? workoutProgress(String planId);

  /// Workouts since Monday.
  int get doneThisWeek;
}

/// Why body weights do not go both ways although the sync is on, or why it could
/// not be switched on.
enum HealthIssue { refused, readRefused, writeRefused, failed }

/// Keeps the body weight the same here and in the health app of the phone.
abstract interface class HealthStore implements Listenable {
  /// `Apple Health` or `Health Connect`
  String get name;

  /// Whether this phone has one.
  bool get isAvailable;
  bool get isOn;

  /// Null while all is well.
  HealthIssue? get issue;

  /// How many days have a weight that was entered here.
  int get ownWeights;

  /// Whether any weight came from there. An iPhone does not tell that reading
  /// was refused.
  bool get hasRead;

  /// Asks for the permissions. [withOlder] also writes the weights from before.
  /// False if nothing was allowed.
  Future<bool> turnOn({required bool withOlder});

  /// What was read and written so far stays.
  Future<void> turnOff();

  /// Reads what is new there and writes what is new here, if it is on.
  Future<void> sync();

  /// Opens the health app. False where only the person can go there.
  Future<bool> openSettings();
}

enum BackupResult {
  done,
  cancelled,
  notABackup,
  tooNew,

  /// Not while a workout runs, as it would be gone.
  running,
  failed,
}

abstract interface class BackupStore {
  Future<BackupResult> save();

  /// Lets a backup be picked and replaces everything with it.
  Future<BackupResult> restore();

  /// Lets a backup be picked and compares it with the data here. Nothing is
  /// changed yet. There is a backup if the result is [BackupResult.done]. It
  /// has to be closed.
  Future<({BackupResult result, OpenBackup? backup})> open();
}

/// A picked backup.
abstract interface class OpenBackup {
  BackupContents get contents;

  /// Adds what is not here yet, also while a workout runs. Null if the data
  /// has changed since it was compared: then nothing was added, and [contents]
  /// is new. Throws if it fails, and everything is as it was.
  Future<Undo?> add();

  /// Replaces everything with it. Not while a workout runs.
  Future<BackupResult> replace();

  /// Removes the copy of the picked file.
  Future<void> close();
}

/// Saves everything on a server of the person by itself, and keeps all phones
/// that do so the same.
abstract interface class AutoBackupStore implements Listenable {
  AutoBackupState get state;

  /// Null while it is off, like [placeName].
  BackupPlace? get place;

  /// Which server or folder it is, for the person.
  String? get placeName;

  /// Whether the data is locked with a password there.
  bool get hasPassword;

  /// Whether the server can be read by everybody in the own network.
  bool get isOpen;

  /// Whether the folder is likely to be on this phone alone.
  bool get isOnlyHere;

  bool get isBusy;

  /// When all of this phone was last on the server.
  DateTime? get savedAt;

  /// Whether something is only on this phone.
  bool get hasUnsaved;
  AutoBackupIssue? get issue;

  /// Nothing is deleted before it has an answer.
  MuchDeleted? get question;

  /// Another phone has a newer version of the app.
  bool get needsUpdate;

  /// Files on the server that cannot be read.
  int get damaged;

  /// There is also data of somebody else.
  bool get hasOtherData;

  /// The phones that save there, this one first.
  List<SavingPhone> get phones;

  /// Whether there is a copy from before this phone joined.
  bool get canGoBack;

  /// Whether it is off and could go on from where it was.
  bool get remembers;

  /// Finds out how things are, for a page that is opened.
  Future<void> look();

  /// Saves and fetches now, whatever happened before.
  Future<void> saveNow();
  Future<void> answer({required bool deletes});
  AutoBackupSetup setUp();

  /// All data stays, on the server too.
  Future<void> turnOff();

  /// Forgets where it was turned off. Turning it on again is a new start.
  Future<void> forget();

  /// Makes everything on this phone as it was before it joined, and turns it
  /// off. Unless it [mayLose] something, that is saved on the server first.
  Future<GoBackEnd> goBack({bool mayLose = false});

  /// The latest first. Throws if the server cannot be reached.
  Future<List<SavedDay>> days();

  /// Compares the data of a [day] with the phone, like [BackupStore.open].
  Future<({BackupResult result, OpenBackup? backup})> openDay(SavedDay day);

  /// Data may only change while one of these says that nothing is open which
  /// would write over it.
  void addQuietPlace(ValueGetter<bool> isQuiet);
  void removeQuietPlace(ValueGetter<bool> isQuiet);

  /// A page above a quiet place was closed.
  void becameQuiet();
  void appShown();

  /// The app may end at any moment after this.
  void appHidden();
}

/// One conversation about a place. Nothing is kept and nothing is changed
/// before one of the last steps: [begin], [join], [goOn] or [keep].
abstract interface class AutoBackupSetup {
  /// What works on this phone.
  List<BackupPlace> get places;

  /// What was typed for the server last time, without the password.
  ({String address, String name})? get before;

  /// Why the last step failed, if the server did.
  AutoBackupIssue? get issue;

  /// Lets the person choose in a [place] other than a server, and looks what is
  /// there. Null if the person chose nothing.
  Future<ServerAnswer?> choose(BackupPlace place);

  /// Looks what is on a server. With [isNearFine] also without encryption in the own
  /// network.
  Future<ServerAnswer> connect({
    required String address,
    required String name,
    required String password,
    bool isNearFine = false,
  });

  /// [connect] with what was typed before a backup was restored.
  Future<ServerAnswer> connectAgain();

  /// Opens [data] with its password or its recovery key.
  Future<UnlockEnd> unlock(FoundData data, String typed);

  /// Locks new data with [password] and returns the recovery key, which is
  /// shown once.
  Future<String> protect(String password);

  /// Begins in an empty place.
  Future<JoinEnd> begin();

  /// What joining [data] would do, or why it cannot be done.
  Future<({JoinPreview? preview, JoinEnd end})> preview(FoundData data);

  /// Joins as in the last preview. If the [phoneCounts], all other phones get
  /// what this one has, and nothing else. [deletes] is the answer to the
  /// [question].
  Future<JoinEnd> join({bool phoneCounts = false, bool? deletes});
  MuchDeleted? get question;

  /// The preview after [JoinEnd.changed].
  JoinPreview? get changed;

  /// Goes on with [data] from where it was turned off.
  Future<JoinEnd> goOn(FoundData data);

  /// The same data in another place or with another login, or with the password
  /// of the data typed again.
  Future<JoinEnd> keep();
}

/// What belongs to this phone and not to the data. It is in no backup.
abstract interface class PhoneStore implements Listenable {
  /// When a backup was last saved. Null if never.
  DateTime? get lastBackup;

  /// A backup was saved now.
  Future<void> noteBackup();

  /// The timeframe the person chose for the Insights pages. Null without one.
  Timeframe? get timeframe;

  Future<void> chooseTimeframe(Timeframe frame);

  /// Follows the phone until the person chooses.
  Appearance get appearance;

  Future<void> chooseAppearance(Appearance appearance);

  /// Whether touches vibrate, see "Vibrate on touch" in Profile. On until
  /// switched off. The end of a rest has its own setting.
  bool get vibratesOnTouch;

  Future<void> chooseVibration(bool onTouch);
}

/// What only the debug section of Profile can do with the data.
abstract interface class DebugStore {
  /// Adds two years of made up training, which ends yesterday. Nothing that is
  /// there is changed.
  Future<void> generateHistory();

  /// Deletes everything the app has stored. Throws StateError while a workout
  /// is running.
  Future<void> clearAll();
}

/// Lets tests and samples decide what today is.
typedef Clock = DateTime Function();

class AppStores {
  const AppStores({
    required this.profile,
    required this.exercises,
    required this.plans,
    required this.session,
    required this.history,
    required this.insights,
    required this.backup,
    this.now = DateTime.now,
    this.health,
    this.autoBackup,
    this.phone,
    this.debug,
    this.liveTarget,
  });
  final ProfileStore profile;
  final ExerciseStore exercises;
  final PlanStore plans;
  final SessionStore session;
  final HistoryStore history;
  final InsightsReader insights;
  final BackupStore backup;
  final Clock now;

  /// Null in samples.
  final HealthStore? health;

  /// Null in samples.
  final AutoBackupStore? autoBackup;

  /// Null where nothing is kept on the phone.
  final PhoneStore? phone;

  /// Null in an app without the debug section.
  final DebugStore? debug;

  /// Where the app was opened from the live card. Whoever goes there sets it
  /// back to null.
  final ValueNotifier<LiveTarget?>? liveTarget;
}
