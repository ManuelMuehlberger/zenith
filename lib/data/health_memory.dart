import 'dart:convert';

import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the health sync knows between two runs of the app. It belongs to the
/// phone, as its permissions do, and is in no backup. None is stored while the
/// sync is off.
// policy: allow-public-api used by the health sync and the debug data.
class HealthMemory {
  HealthMemory({
    required this.since,
    Set<String>? older,
    Map<String, int>? written,
    this.token,
  }) : older = older ?? {},
       written = written ?? {};

  static const key = 'health_sync';
  static final _logger = Logger('HealthMemory');

  /// Entries from this moment on are written.
  final DateTime since;

  /// The ids of earlier entries that are written too, until they are.
  final Set<String> older;

  /// The entries as they were written: id and time in milliseconds.
  final Map<String, int> written;

  /// Up to where the health app was read.
  String? token;

  Future<void> save() async =>
      (await SharedPreferences.getInstance()).setString(
        key,
        jsonEncode({
          'since': since.millisecondsSinceEpoch,
          'older': [...older],
          'written': written,
          'token': token,
        }),
      );

  static Future<void> erase() async =>
      (await SharedPreferences.getInstance()).remove(key);

  /// Null if nothing is stored or it cannot be read.
  static Future<HealthMemory?> read() async {
    final stored = (await SharedPreferences.getInstance()).getString(key);
    if (stored == null) return null;
    try {
      final map = jsonDecode(stored) as Map<String, dynamic>;
      return HealthMemory(
        since: DateTime.fromMillisecondsSinceEpoch(map['since'] as int),
        older: {...(map['older'] as List).cast<String>()},
        written: {...(map['written'] as Map).cast<String, int>()},
        token: map['token'] as String?,
      );
    } on Object catch (error, stackTrace) {
      _logger.warning('The health sync is off again', error, stackTrace);
      return null;
    }
  }
}
