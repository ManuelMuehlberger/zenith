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
    Set<String>? seen,
    Set<String>? deleted,
    this.token,
  }) : older = older ?? {},
       written = written ?? {},
       seen = seen ?? {},
       deleted = deleted ?? {};

  static const key = 'health_sync';
  static final _logger = Logger('HealthMemory');

  /// Entries from this moment on are written.
  final DateTime since;

  /// The ids of earlier entries that are written too, until they are.
  final Set<String> older;

  /// The entries as they were written, or left out on purpose: id and
  /// [clockOf] their time.
  final Map<String, int> written;

  /// The ids of all entries that this phone has ever read, also of deleted ones,
  /// as an older backup brings those back. A backup of another phone has more,
  /// which say nothing about what was deleted here.
  final Set<String> seen;

  /// The ids of entries that were deleted in Zenith. The health app keeps them,
  /// but must not bring them back.
  final Set<String> deleted;

  /// Up to where the health app was read.
  String? token;

  /// What the clock showed, in milliseconds. Entries are stored without a time
  /// zone, so on a journey their moment changes, but not this.
  static int clockOf(DateTime time) => DateTime.utc(
    time.year,
    time.month,
    time.day,
    time.hour,
    time.minute,
    time.second,
    time.millisecond,
  ).millisecondsSinceEpoch;

  Future<void> save() async =>
      (await SharedPreferences.getInstance()).setString(
        key,
        jsonEncode({
          'since': since.millisecondsSinceEpoch,
          'older': [...older],
          'written': written,
          'seen': [...seen],
          'deleted': [...deleted],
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
        seen: {...(map['seen'] as List).cast<String>()},
        // Missing in what an earlier version of the app stored.
        deleted: {...?(map['deleted'] as List?)?.cast<String>()},
        token: map['token'] as String?,
      );
    } on Object catch (error, stackTrace) {
      _logger.warning('The health sync is off again', error, stackTrace);
      return null;
    }
  }
}
