import 'package:uuid/uuid.dart';

import '../constants/app_constants.dart';
import 'typedefs.dart';

class WeightEntry {
  final String id;
  final DateTime timestamp;
  final double value;

  WeightEntry({String? id, required this.timestamp, required this.value})
    : id = id ?? const Uuid().v4();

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
  }) : id = id ?? const Uuid().v4(),
       weightHistory = List.unmodifiable(weightHistory);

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
