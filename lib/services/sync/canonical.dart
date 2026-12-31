import 'dart:convert';

/// The one text for a value, so that equal values are equal texts on every
/// phone: keys sorted, whole numbers without a point.
// policy: allow-public-api what the sync compares and writes.
String canonical(Object? value) => jsonEncode(_plain(value));

Object? _plain(Object? value) => switch (value) {
  null || bool() || String() || int() => value,
  final double number => _number(number),
  final List<Object?> list => [for (final item in list) _plain(item)],
  final Map<String, Object?> map => {
    for (final key in map.keys.toList()..sort()) key: _plain(map[key]),
  },
  _ => throw FormatException('Cannot be synced: ${value.runtimeType}'),
};

/// Above this a double cannot hold every whole number.
const _mostExact = 9007199254740992.0;

num _number(double value) {
  if (!value.isFinite) throw const FormatException('Not a number');
  final isWhole = value == value.truncateToDouble() && value.abs() < _mostExact;
  return isWhole ? value.toInt() : value;
}
