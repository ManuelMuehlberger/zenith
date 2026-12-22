import 'package:zenith/models/exercise.dart';
import 'package:zenith/services/dao/exercise_dao.dart';
import 'package:zenith/services/dao/workout_exercise_dao.dart';

/// A small, fixed catalog, for tests where the ranking matters.
class FakeExerciseDao extends ExerciseDao {
  FakeExerciseDao(this._exercises);

  final List<Exercise> _exercises;

  @override
  Future<List<Exercise>> getAllExercises() async => _exercises;
}

/// How often each exercise was done, by slug.
class FakeExerciseFrequency extends WorkoutExerciseDao {
  FakeExerciseFrequency([this._frequency = const {}]);

  final Map<String, int> _frequency;

  @override
  Future<Map<String, int>> getExerciseFrequency() async => _frequency;
}
