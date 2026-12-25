import '../../solid/solid_model.dart';

/// How a machine comes to rest on its lock, and gives way a little when a plate
/// goes on.
// policy: allow-public-api shared by the picker and its drawing
class LockMotion {
  var _way = 1.0;
  var _speed = 0.0;

  /// How far the machine gives way.
  double get give => _give;
  var _give = 0.0;

  /// Lifts the weight off its lock, so that the next steps lock it.
  void open() => _way = 0;

  void rest() {
    _way = 1;
    _give = _speed = 0;
  }

  /// A plate went on, or with [off] came off.
  void push({bool off = false}) => _speed += off ? -.025 : .05;

  /// How much of the part from [start] to [end] of the way is done.
  double part(double start, double end) =>
      softly((_way - start) / (end - start));

  /// The next picture. False once it rests.
  bool step() {
    if (_way < 1) _way += .017;
    _speed = (_speed - _give * .16) * .76;
    _give += _speed;
    if (_way < 1 || _give.abs() > .001 || _speed.abs() > .001) return true;
    rest();
    return false;
  }
}
