import 'brake.dart';
import 'place.dart';
import 'sync_engine.dart';
import 'sync_worker.dart';
import 'thinning.dart';
import 'worker_database.dart';

/// Makes the place in the isolate of a worker, with what it can ask the app for.
/// It is sent there, so it may hold nothing but plain values.
// policy: allow-public-api what kind of place it is, and where.
typedef PlaceMaker = Place Function(WorkerTools tools);

/// A [SyncEngine] that runs beside the app.
// policy: allow-public-api what the app syncs with.
final class WorkerEngine implements SyncRunner {
  WorkerEngine(this._worker, this._place, {this.keeping = const Keeping()});

  final SyncWorker _worker;
  final PlaceMaker _place;
  final Keeping keeping;
  Future<SyncReport>? _running;

  @override
  Future<SyncReport> run({
    BrakeQuestion? asked,
    BrakeAnswer? answer,
    bool isByHand = false,
  }) => _running ??= _run(
    _engineRun(_place, keeping, asked, answer, isByHand: isByHand),
  ).whenComplete(() => _running = null);

  Future<SyncReport> _run(SyncWork<SyncReport> work) async {
    try {
      return await _worker.run(work);
    } on Abandoned {
      return const SyncReport(SyncOutcome.unfinished);
    }
  }

  @override
  Future<void> close() => _worker.close();
}

/// Holds its own parameters and nothing else, as it is sent.
SyncWork<SyncReport> _engineRun(
  PlaceMaker place,
  Keeping keeping,
  BrakeQuestion? asked,
  BrakeAnswer? answer, {
  required bool isByHand,
}) => (tools) {
  final engine = SyncEngine(place(tools), tools.around, keeping: keeping);
  return engine.run(asked: asked, answer: answer, isByHand: isByHand);
};
