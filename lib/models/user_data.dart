import 'package:uuid/uuid.dart';

import '../constants/app_constants.dart';
import 'typedefs.dart';

class WeightEntry {
  final String id;
  final DateTime timestamp;
  final double value;

  WeightEntry({String? id, required this.timestamp, required this.value})
    : id = id ?? const Uuid().v4();

  /// One that another app put into the health app of the phone, where it has
  /// the id [healthId].
  WeightEntry.fromHealth(
    String healthId, {
    required this.timestamp,
    required this.value,
  }) : id = '$_healthPrefix$healthId';

  /// Made up by the debug section of Profile.
  WeightEntry.madeUp({required this.timestamp, required this.value})
    : id = '$_madeUpPrefix${const Uuid().v4()}';

  static const _healthPrefix = 'health:';
  static const _madeUpPrefix = 'debug:';

  /// The id of the entry for the weight [healthId] of the health app.
  static String idFromHealth(String healthId) => '$_healthPrefix$healthId';

  bool get isFromHealth => id.startsWith(_healthPrefix);

  /// These never leave Zenith.
  bool get isMadeUp => id.startsWith(_madeUpPrefix);

  Map<String, dynamic> toMap() {
    return {'id': id, 'timestamp': timestamp.toIso8601String(), 'value': value};
  }

  factory WeightEntry.fromMap(Map<String, dynamic> map) {
    return WeightEntry(
      id: map['id'] as String? ?? const Uuid().v4(),
      timestamp: map['timestamp'] != null
          ? DateTime.parse(map['timestamp'] as String)
          : DateTime.now(),
      value: map['value']?.toDouble() ?? 0.0,
    );
  }
}

class UserData {
  final UserDataId id;
  final String name;
  final Units units; // metric or imperial
  final List<WeightEntry> weightHistory;
  final DateTime createdAt;

  /// The body shown in muscle figures, 'female' or 'male'.
  final String figure;

  /// Workouts per week.
  final int weeklyGoal;
  final int restSeconds;
  final bool vibrate;
  final bool restSound;

  final bool restTimer;

  /// 'zenith', 'competition' or 'iron'.
  final String plateColours;

  /// The plate sizes that are switched off.
  final List<double> platesOffKg;
  final List<double> platesOffLb;

  /// The dumbbells of the gym, empty for the usual ones.
  final List<double> dumbbellsKg;
  final List<double> dumbbellsLb;

  UserData({
    UserDataId? id,
    required this.name,
    required this.units,
    required List<WeightEntry> weightHistory,
    required this.createdAt,
    this.figure = 'female',
    this.weeklyGoal = 3,
    this.restSeconds = 120,
    this.vibrate = true,
    this.restSound = false,
    this.restTimer = true,
    this.plateColours = 'zenith',
    List<double> platesOffKg = const [15],
    List<double> platesOffLb = const [],
    List<double> dumbbellsKg = const [],
    List<double> dumbbellsLb = const [],
  }) : id = id ?? const Uuid().v4(),
       weightHistory = List.unmodifiable(weightHistory),
       platesOffKg = List.unmodifiable(platesOffKg),
       platesOffLb = List.unmodifiable(platesOffLb),
       dumbbellsKg = List.unmodifiable(dumbbellsKg),
       dumbbellsLb = List.unmodifiable(dumbbellsLb);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'units': units.name, // Convert enum to string for storage
      'createdAt': createdAt.toIso8601String(),
      'figure': figure,
      'weeklyGoal': weeklyGoal,
      'restSeconds': restSeconds,
      'vibrate': vibrate ? 1 : 0,
      'restSound': restSound ? 1 : 0,
      'restTimer': restTimer ? 1 : 0,
      'plateColours': plateColours,
      'platesOffKg': platesOffKg.join(','),
      'platesOffLb': platesOffLb.join(','),
      'dumbbellsKg': dumbbellsKg.join(','),
      'dumbbellsLb': dumbbellsLb.join(','),
    };
  }

  factory UserData.fromMap(Map<String, dynamic> map) {
    return UserData(
      id: _readNullableString(map, 'id') ?? const Uuid().v4(),
      name: _readNullableString(map, 'name') ?? '',
      units: Units.fromString(_readNullableString(map, 'units') ?? 'metric'),
      weightHistory:
          [], // Weight history will be loaded separately from WeightEntry table
      createdAt: _readNullableDateTime(map, 'createdAt') ?? DateTime.now(),
      figure: _readNullableString(map, 'figure') ?? 'female',
      weeklyGoal: map['weeklyGoal'] as int? ?? 3,
      restSeconds: map['restSeconds'] as int? ?? 120,
      vibrate: map['vibrate'] != 0,
      restSound: map['restSound'] == 1,
      restTimer: map['restTimer'] != 0,
      plateColours: _readNullableString(map, 'plateColours') ?? 'zenith',
      platesOffKg: _readSizes(map, 'platesOffKg', missing: '15'),
      platesOffLb: _readSizes(map, 'platesOffLb'),
      dumbbellsKg: _readSizes(map, 'dumbbellsKg'),
      dumbbellsLb: _readSizes(map, 'dumbbellsLb'),
    );
  }

  UserData copyWith({
    UserDataId? id,
    String? name,
    Units? units,
    List<WeightEntry>? weightHistory,
    DateTime? createdAt,
    String? figure,
    int? weeklyGoal,
    int? restSeconds,
    bool? vibrate,
    bool? restSound,
    bool? restTimer,
    String? plateColours,
    List<double>? platesOffKg,
    List<double>? platesOffLb,
    List<double>? dumbbellsKg,
    List<double>? dumbbellsLb,
  }) {
    return UserData(
      id: id ?? this.id,
      name: name ?? this.name,
      units: units ?? this.units,
      weightHistory: weightHistory ?? this.weightHistory,
      createdAt: createdAt ?? this.createdAt,
      figure: figure ?? this.figure,
      weeklyGoal: weeklyGoal ?? this.weeklyGoal,
      restSeconds: restSeconds ?? this.restSeconds,
      vibrate: vibrate ?? this.vibrate,
      restSound: restSound ?? this.restSound,
      restTimer: restTimer ?? this.restTimer,
      plateColours: plateColours ?? this.plateColours,
      platesOffKg: platesOffKg ?? this.platesOffKg,
      platesOffLb: platesOffLb ?? this.platesOffLb,
      dumbbellsKg: dumbbellsKg ?? this.dumbbellsKg,
      dumbbellsLb: dumbbellsLb ?? this.dumbbellsLb,
    );
  }
}

String? _readNullableString(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value == null) {
    return null;
  }
  if (value is String) {
    return value;
  }
  throw FormatException('Invalid "$key" for UserData: expected String');
}

/// Numbers separated by commas, [missing] where there is no value.
List<double> _readSizes(
  Map<String, dynamic> map,
  String key, {
  String missing = '',
}) => [
  for (final part in (_readNullableString(map, key) ?? missing).split(','))
    ?double.tryParse(part),
];

DateTime? _readNullableDateTime(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value == null) {
    return null;
  }
  if (value is String) {
    return DateTime.parse(value);
  }
  throw FormatException('Invalid "$key" for UserData: expected ISO8601 string');
}
