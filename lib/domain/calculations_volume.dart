import 'history.dart';
import 'insights.dart';
import 'muscle.dart';

// Stubs from F1, filled in by D2. Pure functions, no clock and no store.

VolumeReport volumeReport(
  List<PastWorkout> history, {
  required DateTime today,
  required Timeframe frame,
  required VolumeUnit unit,
  Muscle? muscle,
  int? block,
}) => throw UnimplementedError();
