import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/exercise_switch_service.dart';

import '../helpers/test_database.dart';

final _noon = DateTime(2026, 12, 22, 12);

void main() {
  useTestDatabase();
  final service = ExerciseSwitchService.instance;

  setUp(service.load);

  Future<void> record(
    String from,
    String to, {
    String workout = 'today',
    bool hasSets = false,
  }) => service.record(
    workoutId: workout,
    from: from,
    to: to,
    at: _noon,
    hasSets: hasSets,
  );

  List<(String, String)> made() => [
    for (final entry in service.switches) (entry.from, entry.to),
  ];

  test('keeps from, to and when', () async {
    await record('bench', 'press');

    final entry = service.switches.single;
    expect((entry.from, entry.to, entry.at), ('bench', 'press', _noon));
    expect(await countRows('ExerciseSwitch'), 1);
  });

  test('two in a row keep the start and the end', () async {
    await record('bench', 'press');
    await record('press', 'fly');

    expect(made(), [('bench', 'fly')]);
  });

  test('switching back keeps nothing', () async {
    await record('bench', 'press');
    await record('press', 'fly');
    await record('fly', 'bench');

    expect(made(), isEmpty);
  });

  test('a switch of another workout is not continued', () async {
    await record('bench', 'press', workout: 'monday');
    await record('press', 'fly');

    expect(made(), [('bench', 'press'), ('press', 'fly')]);
  });

  test('after logged sets the next switch counts by itself', () async {
    await record('bench', 'press');
    await record('press', 'fly', hasSets: true);

    expect(made(), [('bench', 'press'), ('press', 'fly')]);
  });

  test('a discarded workout is forgotten, others stay', () async {
    await record('bench', 'press');
    await record('squat', 'lunge', workout: 'monday');

    await service.forget('today');

    expect(made(), [('squat', 'lunge')]);
  });

  test('the table is made once', () async {
    final db = await DatabaseHelper().database;

    await ExerciseSwitchService.createTable(db);

    expect(await countRows('ExerciseSwitch'), 0);
  });
}
