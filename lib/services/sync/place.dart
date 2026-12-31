import 'dart:typed_data';

/// A file as a place lists it.
// policy: allow-public-api the interface to a place.
typedef PlaceFile = ({String name, int? size});

/// Where the files of the sync are kept. It only has to store, list, read and
/// delete files. Nothing is asked of times, versions or locks, as places differ
/// in them.
// policy: allow-public-api the interface to a place.
abstract interface class Place {
  /// Can be behind, and can name a file twice.
  Future<List<PlaceFile>> list();

  Future<Uint8List> read(String name);

  /// Writes a new file. No name is ever used twice.
  Future<void> write(String name, Uint8List content);

  /// Fine if it is gone already.
  Future<void> delete(String name);
}

// policy: allow-public-api what the page says about a place that failed.
enum PlaceProblem {
  /// No network, or no answer. It is tried again.
  offline,

  /// Wrong name or password. Not tried again before a person did something, as
  /// many places lock out after a few times.
  refused,

  /// The place wants to be asked for the password in a way that Zenith does not
  /// know. Another password does not help.
  unsupported,

  /// No space left.
  full,

  /// The file is not there, or the folder that all is to be kept in.
  gone,

  /// The server cannot prove who it is, so nothing was sent to it.
  notSafe,

  /// Something else answers, or in a way that is not understood.
  strange,
}

// policy: allow-public-api the only error of a place.
final class PlaceError implements Exception {
  const PlaceError(this.problem);
  final PlaceProblem problem;
  @override
  String toString() => 'PlaceError: ${problem.name}';
}
