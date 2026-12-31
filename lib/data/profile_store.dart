import 'package:flutter/foundation.dart';

import '../constants/app_constants.dart'; // policy: allow-boundary UserData.units is declared there.
import '../domain/insights.dart';
import '../domain/muscle.dart';
import '../domain/profile.dart';
import '../domain/stores.dart';
import '../models/gym.dart';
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
    for (final entry in entries) _dayOf(entry): entry,
  };

  Profile _profileOf(UserData data) => _inGym(
    Profile(
      name: data.name,
      figure: data.figure == FigureShape.male.name
          ? FigureShape.male
          : FigureShape.female,
      unit: data.units == Units.imperial ? WeightUnit.lb : WeightUnit.kg,
      weeklyGoal: data.weeklyGoal,
      restSeconds: data.restSeconds,
      vibrate: data.vibrate,
      restSound: data.restSound,
      restTimer: data.restTimer,
      plateColours:
          PlateColours.values.asNameMap()[data.plateColours] ??
          PlateColours.zenith,
    ),
  );

  @override
  Profile get newProfile => _inGym(const Profile(name: ''));

  /// [profile] with what the gym has.
  Profile _inGym(Profile profile) {
    final gym = _service.currentGym;
    return profile.copyWith(
      platesOffKg: gym.platesOffKg,
      platesOffLb: gym.platesOffLb,
      dumbbellsKg: gym.dumbbellsKg,
      dumbbellsLb: gym.dumbbellsLb,
      highestLevel: gym.highestLevel,
    );
  }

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
        restSound: profile.restSound,
        restTimer: profile.restTimer,
        plateColours: profile.plateColours.name,
      ),
      gym: Gym(
        id: _service.currentGym.id,
        platesOffKg: profile.platesOffKg,
        platesOffLb: profile.platesOffLb,
        dumbbellsKg: profile.dumbbellsKg,
        dumbbellsLb: profile.dumbbellsLb,
        highestLevel: profile.highestLevel,
      ),
    );
  });

  @override
  Future<void> saveBodyWeight(double kg) =>
      _queue.run(() => _service.saveDailyWeight(kg, now()));

  /// Called with the ids of entries that were deleted here, before they are
  /// gone, so that the health app does not bring them back.
  Future<void> Function(Iterable<String> ids)? onWeightsDeleted;

  @override
  Future<Undo> changeBodyWeight(DateTime day, double? kg) =>
      _queue.run(() async {
        final before = _entriesOn(day);
        if (kg == null) {
          await _putDay(day, const []);
        } else {
          final last = before.where((entry) => !entry.isFromHealth).lastOrNull;
          await _service.saveDailyWeight(
            kg,
            last == null
                ? day.add(const Duration(hours: 12))
                : last.timestamp.toLocal().add(_later),
          );
        }
        return () => _queue.run(() => _putBack(day, before));
      });

  /// The health app only takes a change with a later time than before.
  static const _later = Duration(milliseconds: 1);

  List<WeightEntry> _entriesOn(DateTime day) => [
    for (final entry in data?.weightHistory ?? const <WeightEntry>[])
      if (_dayOf(entry) == day) entry,
  ];

  Future<void> _putBack(DateTime day, List<WeightEntry> before) {
    final times = {
      for (final entry in _entriesOn(day)) entry.id: entry.timestamp,
    };
    return _putDay(day, [
      for (final entry in before)
        if (times[entry.id] case final time? when time.isAfter(entry.timestamp))
          WeightEntry(
            id: entry.id,
            timestamp: time.add(_later),
            value: entry.value,
          )
        else
          entry,
    ]);
  }

  Future<void> _putDay(DateTime day, List<WeightEntry> entries) async {
    final kept = {for (final entry in entries) entry.id};
    final gone = [
      for (final entry in _entriesOn(day))
        if (!kept.contains(entry.id)) entry.id,
    ];
    if (gone.isNotEmpty) await onWeightsDeleted?.call(gone);
    await _service.putWeightsOfDay(day, entries);
  }

  static DateTime _dayOf(WeightEntry entry) {
    final time = entry.timestamp.toLocal();
    return DateTime(time.year, time.month, time.day);
  }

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
