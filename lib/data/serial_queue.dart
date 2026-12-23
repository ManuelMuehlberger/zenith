/// Runs changes one after the other, so that the reading after one write cannot
/// finish after the reading of a later one.
// policy: allow-public-api shared by the stores.
class SerialQueue {
  Future<void>? _last;

  Future<T> run<T>(Future<T> Function() change) {
    final previous = _last;
    // A change that throws at once fails like any other.
    final result = previous == null
        ? Future.sync(change)
        : previous.then((_) => change());
    late final Future<void> settled;
    settled = result.then<void>((_) {}, onError: (Object _) {}).whenComplete(
      () {
        if (identical(_last, settled)) _last = null;
      },
    );
    _last = settled;
    return result;
  }
}
