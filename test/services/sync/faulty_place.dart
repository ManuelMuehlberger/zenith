import 'dart:math';
import 'dart:typed_data';

import 'package:zenith/services/sync/place.dart';

/// What can go wrong in one call.
enum Fault {
  offline,
  refused,
  full,

  /// Only a part of the answer arrives, without an error.
  cutAnswer,

  /// A part of the file is stored, and the call fails.
  halfFile,

  /// A part of the file is stored, and the place says it is all.
  halfFileSaidWhole,

  /// Nothing is stored, and the place says it is all.
  nothingSaidWhole,

  /// It was done, but the answer is lost.
  lostAnswer,

  /// The list is that of an earlier time.
  oldList,
}

/// A place in memory that fails as real ones do.
class FaultyPlace implements Place {
  FaultyPlace(this.random);

  final Random random;
  final files = <String, Uint8List>{};

  /// Every call so far, as `kind name`.
  final calls = <String>[];

  /// Which fault a call has, or null.
  Fault? Function(String kind)? faultOf;

  /// Whether sizes are listed.
  bool saysSizes = true;

  /// Whether every file is listed twice, as Drive allows two of one name.
  bool listsTwice = false;

  var _old = <PlaceFile>[];

  Fault? _begin(String kind, [String name = '']) {
    calls.add('$kind $name'.trim());
    final fault = faultOf?.call(kind);
    if (fault == Fault.offline) throw const PlaceError(PlaceProblem.offline);
    if (fault == Fault.refused) throw const PlaceError(PlaceProblem.refused);
    return fault;
  }

  void _end(Fault? fault) {
    if (fault == Fault.lostAnswer) throw const PlaceError(PlaceProblem.offline);
  }

  Uint8List _cut(Uint8List bytes) => Uint8List.fromList(
    bytes.sublist(0, random.nextInt(max(1, bytes.length))),
  );

  @override
  Future<List<PlaceFile>> list() async {
    final fault = _begin('list');
    if (fault == Fault.oldList) return _old;
    final now = [
      for (final MapEntry(:key, :value) in files.entries)
        for (var i = 0; i < (listsTwice ? 2 : 1); i++)
          (name: key, size: saysSizes ? value.length : null),
    ];
    _old = now;
    _end(fault);
    return now;
  }

  @override
  Future<Uint8List> read(String name) async {
    final fault = _begin('read', name);
    final bytes = files[name];
    if (bytes == null) throw const PlaceError(PlaceProblem.gone);
    _end(fault);
    return fault == Fault.cutAnswer ? _cut(bytes) : bytes;
  }

  @override
  Future<void> write(String name, Uint8List content) async {
    final fault = _begin('write', name);
    if (files.containsKey(name)) throw StateError('$name was written twice');
    if (fault == Fault.nothingSaidWhole) return;
    if (fault == Fault.full) throw const PlaceError(PlaceProblem.full);
    final isHalf = fault == Fault.halfFile || fault == Fault.halfFileSaidWhole;
    files[name] = isHalf ? _cut(content) : content;
    if (fault == Fault.halfFile) throw const PlaceError(PlaceProblem.offline);
    _end(fault);
  }

  @override
  Future<void> delete(String name) async {
    final fault = _begin('delete', name);
    files.remove(name);
    _end(fault);
  }
}
