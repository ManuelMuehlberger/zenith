import 'package:flutter/foundation.dart';

import '../domain/cover.dart';
import '../domain/plan_saving.dart';
import '../domain/stores.dart';
import '../services/database_helper.dart';
import '../services/export_import_service.dart';
import '../services/health_bridge.dart';
import '../services/sync/synced_weights.dart';
import 'backup_store.dart';
import 'exercise_store.dart';
import 'health_sync.dart';
import 'history_store.dart';
import 'insights_reader.dart';
import 'phone_store.dart';
import 'plan_store.dart';
import 'profile_store.dart';
import 'session_store.dart';

/// The stores of the real app. Call [load] once before the first page.
// policy: allow-public-api what the app is started with.
class RealStores extends AppStores {
  RealStores._(
    this._profile,
    this._exercises,
    this._history,
    this._plans,
    this._session,
    this._insights,
    this._health,
    this._phone,
    StoredBackupStore backup,
    Clock now,
    DebugStore? debug,
    ValueNotifier<LiveTarget?> liveTarget,
  ) : super(
        profile: _profile,
        exercises: _exercises,
        plans: _plans,
        session: _session,
        history: _history,
        insights: _insights,
        backup: backup,
        health: _health,
        phone: _phone,
        now: now,
        debug: debug,
        liveTarget: liveTarget,
      );

  final StoredProfileStore _profile;
  final StoredExerciseStore _exercises;
  final StoredHistoryStore _history;
  final StoredPlanStore _plans;
  final RunningSessionStore _session;
  final StoredInsightsReader _insights;
  final HealthSync _health;
  final StoredPhoneStore _phone;

  /// Reads everything. Throws if the data cannot be read, so that no screen
  /// takes it for gone.
  Future<void> load() async {
    await _phone.load();
    await _exercises.load();
    await _profile.load();
    await _history.load();
    await _plans.load();
    await _session.load();
    await _health.load();
  }

  /// Reads what adding a backup can change. What belongs to the phone stays,
  /// and so does the running workout, with its clock.
  Future<void> loadAdded() async {
    await _exercises.load();
    await _profile.load();
    await _history.load();
    await _plans.load();
  }

  void dispose() {
    _phone.dispose();
    _health.dispose();
    _insights.dispose();
    _plans.dispose();
    _history.dispose();
    _exercises.dispose();
    _session.dispose();
    _profile.dispose();
  }
}

// policy: allow-public-api the one place the real stores are put together.
RealStores realStores({
  Clock now = DateTime.now,
  ExportImportService? backupService,
  void Function()? onReloadFailed,
  Future<Uint8List?> Function(CoverSpec cover, String? folder)? drawCover,
  DebugStore Function(Future<void> Function() reload)? debug,
  HealthBridge healthBridge = const HealthBridgeService(),
}) {
  final profile = StoredProfileStore(now: now);
  final exercises = StoredExerciseStore(now: now);
  final history = StoredHistoryStore(exercises: exercises);
  final plans = StoredPlanStore(
    exercises: exercises,
    history: history,
    profile: profile,
    now: now,
  );
  final phone = StoredPhoneStore(now: now);
  final liveTarget = ValueNotifier<LiveTarget?>(null);
  late final RealStores stores;
  Future<void> reading(Future<void> Function() load) async {
    try {
      await load();
    } catch (_) {
      onReloadFailed?.call();
      rethrow;
    }
  }

  Future<void> reload() => reading(stores.load);

  return stores = RealStores._(
    profile,
    exercises,
    history,
    plans,
    RunningSessionStore(
      now: now,
      exerciseEdits: exercises.edits,
      saveBodyWeight: profile.saveBodyWeight,
      liveTarget: liveTarget,
      usual: plans.usualFor,
      lastWorkout: () => history.workouts.firstOrNull?.startedAt,
      planOf: (id) => storedPlan(plans, id),
      dumbbells: () => profile.profile?.dumbbells,
      drawCover: drawCover == null
          ? null
          : (cover) => drawCover(cover, plans.coverFolder),
    ),
    StoredInsightsReader(
      history: history,
      plans: plans,
      profile: profile,
      exercises: exercises,
      now: now,
    ),
    HealthSync(
      profile: profile,
      bridge: healthBridge,
      now: now,
      syncedWeights: () async =>
          readSyncedWeights(await DatabaseHelper().database),
    ),
    phone,
    StoredBackupStore(
      service: backupService,
      onSaved: phone.noteBackup,
      // Pages must not show what was read before the restore, or nothing.
      reload: reload,
      reloadAdded: () => reading(stores.loadAdded),
      onWeightsGone: (ids) async => profile.onWeightsDeleted?.call(ids),
    ),
    now,
    debug?.call(reload),
    liveTarget,
  );
}
