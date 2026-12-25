import 'package:flutter/foundation.dart';

import '../constants/app_constants.dart'; // policy: allow-boundary UserData.units is declared there.
import '../domain/insights.dart';
import '../domain/muscle.dart';
import '../domain/profile.dart';
import '../domain/stores.dart';
import '../models/user_data.dart';
import '../services/user_service.dart';
import 'serial_queue.dart';

/// The profile and body weight on top of [UserService].
// policy: allow-public-api the ProfileStore of the real app.
class StoredProfileStore extends ChangeNotifier implements ProfileStore {
  StoredProfileStore({UserService? service, this.now = DateTime.now})
    : _service = service ?? UserService.instance {
    _service.addListener(notifyListeners);
  }

  final UserService _service;
  final Clock now;
  final SerialQueue _queue = SerialQueue();
  UserData? _mapped;
  Profile? _profile;
  List<BodyWeightEntry> _bodyWeights = const [];
  List<WeightEntry> _ownWeights = const [];

  /// Changes with every change of the profile or the body weight.
  UserData? get data => _service.currentProfile;

  Future<void> load() => _service.reloadProfile();

  @override
  Profile? get profile {
    _map();
    return _profile;
  }

  /// One entry per day, oldest first. What was entered in Zenith counts before
  /// what came from the health app, and of several the last one of the day.
  List<BodyWeightEntry> get bodyWeights {
    _map();
    return _bodyWeights;
  }

  /// The entry of each day that was entered in Zenith, oldest first.
  List<WeightEntry> get ownWeights {
    _map();
    return _ownWeights;
  }

  void _map() {
    final data = this.data;
    if (identical(data, _mapped)) return;
    _mapped = data;
    _profile = data == null ? null : _profileOf(data);
    final history = [...?data?.weightHistory]
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final own = _byDay(history.where((entry) => !entry.isFromHealth));
    final byDay = {
      ..._byDay(history.where((entry) => entry.isFromHealth)),
      ...own,
    };
    final days = [...byDay.keys]..sort();
    _ownWeights = List.unmodifiable(own.values);
    _bodyWeights = List.unmodifiable([
      for (final day in days) BodyWeightEntry(date: day, kg: byDay[day]!.value),
    ]);
  }

  static Map<DateTime, WeightEntry> _byDay(Iterable<WeightEntry> entries) => {
    for (final entry in entries)
      if (entry.timestamp.toLocal() case final time)
        DateTime(time.year, time.month, time.day): entry,
  };

  Profile _profileOf(UserData data) => Profile(
    name: data.name,
    figure: data.figure == FigureShape.male.name
        ? FigureShape.male
        : FigureShape.female,
    unit: data.units == Units.imperial ? WeightUnit.lb : WeightUnit.kg,
    weeklyGoal: data.weeklyGoal,
    restSeconds: data.restSeconds,
    vibrate: data.vibrate,
    restTimer: data.restTimer,
    plateColours:
        PlateColours.values.asNameMap()[data.plateColours] ??
        PlateColours.zenith,
    platesOffKg: data.platesOffKg,
    platesOffLb: data.platesOffLb,
    dumbbellsKg: data.dumbbellsKg,
    dumbbellsLb: data.dumbbellsLb,
  );

  @override
  Future<void> save(Profile profile) => _queue.run(() async {
    // Reading first, so that an unread profile cannot lead to a second one.
    if (data == null) await _service.reloadProfile();
    final base =
        data ??
        UserData(
          name: profile.name,
          units: Units.metric,
          weightHistory: const [],
          createdAt: now(),
        );
    await _service.saveUserProfile(
      base.copyWith(
        name: profile.name.trim(),
        figure: profile.figure.name,
        units: profile.unit == WeightUnit.lb ? Units.imperial : Units.metric,
        weeklyGoal: profile.weeklyGoal,
        restSeconds: profile.restSeconds,
        vibrate: profile.vibrate,
        restTimer: profile.restTimer,
        plateColours: profile.plateColours.name,
        platesOffKg: profile.platesOffKg,
        platesOffLb: profile.platesOffLb,
        dumbbellsKg: profile.dumbbellsKg,
        dumbbellsLb: profile.dumbbellsLb,
      ),
    );
  });

  @override
  Future<void> saveBodyWeight(double kg) =>
      _queue.run(() => _service.saveDailyWeight(kg, now()));

  /// Stores what was [found] in the health app and removes the entries with the
  /// ids [gone].
  Future<void> keepHealthWeights(
    List<WeightEntry> found, {
    Iterable<String> gone = const [],
  }) => _queue.run(() => _service.keepHealthWeights(found, gone: gone));

  @override
  void dispose() {
    _service.removeListener(notifyListeners);
    super.dispose();
  }
}
