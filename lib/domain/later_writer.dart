import 'dart:async';

/// Stores what a page shows while it is changed: at once, or after a short
/// pause when many small changes follow each other. Writes follow each other,
/// and a later value takes the place of one that still waits.
// policy: allow-public-api shared by the pages that store at once.
class LaterWriter<T extends Object> {
  LaterWriter(this._write, {this.onFailed});

  /// How long changes are gathered.
  static const pause = Duration(milliseconds: 500);

  /// Between the tries of [finish].
  static const retryAfter = Duration(seconds: 1);
  static const _tries = 3;

  final Future<void> Function(T value) _write;
  final void Function()? onFailed;

  T? _pending;
  Timer? _timer;
  var _running = 0;
  Future<bool> _writes = Future.value(true);

  /// Whether something is not stored yet.
  bool get busy => _pending != null || _running > 0;

  /// Stores [value], with [gather] only after the pause.
  void put(T value, {bool gather = false}) {
    _pending = value;
    _timer?.cancel();
    if (gather) {
      _timer = Timer(pause, () => unawaited(flush()));
    } else {
      unawaited(flush());
    }
  }

  /// Writes what waits. False when that failed, then it is still waiting and
  /// goes with the next write.
  Future<bool> flush() {
    _timer?.cancel();
    return _writes = _writes.then((_) => _next());
  }

  Future<bool> _next() async {
    final value = _pending;
    if (value == null) return true;
    _pending = null;
    _running++;
    try {
      await _write(value);
      return true;
    } catch (_) {
      _pending ??= value;
      onFailed?.call();
      return false;
    } finally {
      _running--;
    }
  }

  /// Like [flush] for a page that is left: a failed write is tried again.
  Future<bool> finish() async {
    for (var round = 1; ; round++) {
      if (await flush()) return true;
      if (round == _tries || _pending == null) return false;
      await Future<void>.delayed(retryAfter);
    }
  }

  /// Forgets what waits.
  void drop() {
    _timer?.cancel();
    _pending = null;
  }
}
