import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Clears what earlier versions of the app kept in SharedPreferences.
class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  DatabaseService._internal();

  final Logger _logger = Logger('DatabaseService');

  static DatabaseService get instance => _instance;

  static const List<String> _legacyKeys = [
    'workouts',
    'active_workout',
    'app_settings',
  ];

  Future<void> clearAllData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in _legacyKeys) {
        await prefs.remove(key);
      }
    } catch (e) {
      _logger.severe('Failed to clear legacy data: $e');
    }
  }
}
