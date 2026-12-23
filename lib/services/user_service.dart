import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../constants/app_constants.dart';
import '../models/user_data.dart';
import '../utils/unit_converter.dart';
import 'dao/user_dao.dart';
import 'dao/weight_entry_dao.dart';
import 'insights/insight_feed_service.dart';

class UserService with ChangeNotifier {
  static final UserService _instance = UserService._internal();
  final Logger _logger = Logger('UserService');

  factory UserService({UserDao? userDao, WeightEntryDao? weightEntryDao}) {
    _instance._userDao = userDao ?? UserDao();
    _instance._weightEntryDao = weightEntryDao ?? WeightEntryDao();
    return _instance;
  }
  UserService._internal() {
    _userDao = UserDao();
    _weightEntryDao = WeightEntryDao();
  }

  static UserService get instance => _instance;

  // Inject DAOs
  late UserDao _userDao;
  late WeightEntryDao _weightEntryDao;

  UserData? _currentProfile;

  @visibleForTesting
  set currentProfileForTesting(UserData? profile) => _currentProfile = profile;

  UserData? get currentProfile => _currentProfile;

  /// Loads the profile. If that fails, the last loaded one stays.
  Future<void> loadUserProfile() async {
    try {
      await reloadProfile();
    } catch (e, stackTrace) {
      _logger.severe('Failed to load user profile', e, stackTrace);
      notifyListeners();
    }
  }

  /// Like [loadUserProfile], but throws if the profile cannot be read.
  Future<void> reloadProfile() async {
    final users = await _userDao.getAll();
    _currentProfile = users.isEmpty
        ? null
        : await _withStoredWeights(users.first);
    _logger.info('Loaded profile: ${_currentProfile?.id ?? 'none'}');
    notifyListeners();
  }

  /// Stores the body weight of the day of [timestamp]. It replaces what was
  /// entered on that day.
  Future<void> saveDailyWeight(double value, DateTime timestamp) async {
    final profile = _currentProfile;
    if (profile == null) {
      throw StateError('No user profile loaded');
    }
    final history = await _weightEntryDao.replaceDay(
      profile.id,
      WeightEntry(timestamp: timestamp, value: value),
    );
    _currentProfile = profile.copyWith(weightHistory: history);
    try {
      await InsightFeedService.instance.invalidateCache();
    } catch (e, stackTrace) {
      _logger.warning('Failed to clear the insight feed', e, stackTrace);
    }
    notifyListeners();
  }

  Future<UserData> _withStoredWeights(UserData profile) async =>
      profile.copyWith(
        weightHistory: await _weightEntryDao.getWeightEntriesByUserId(
          profile.id,
        ),
      );

  Future<void> saveUserProfile(UserData profile) async {
    _logger.info('Saving user profile for id: ${profile.id}');
    if (profile.name.trim().isEmpty) {
      _logger.warning('User name is empty');
      throw ArgumentError('User name cannot be empty');
    }

    try {
      await _userDao.saveWithWeightHistory(profile);
      // The stored history can have entries that this copy does not.
      _currentProfile = await _withStoredWeights(profile);
    } catch (e, stackTrace) {
      _logger.severe('Failed to save user profile', e, stackTrace);
      throw Exception('Failed to save user profile: $e');
    }
    await InsightFeedService.instance.invalidateCache();
    notifyListeners();
  }

  /// Throws if the database cannot be read. Reporting "no profile" instead
  /// would lead an existing user to create a second one.
  Future<bool> isOnboardingComplete() async =>
      (await _userDao.getAll()).isNotEmpty;

  Future<WeightEntry> recordWeightEntry({
    required double value,
    DateTime? timestamp,
  }) async {
    final profile = _currentProfile;
    if (profile == null) {
      _logger.warning('Cannot record weight entry without a loaded profile');
      throw StateError('No user profile loaded');
    }

    final entry = WeightEntry(
      timestamp: timestamp ?? DateTime.now(),
      value: value,
    );

    await _weightEntryDao.addWeightEntryForUser(profile.id, entry);

    final updatedHistory = [...profile.weightHistory, entry]
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    _currentProfile = profile.copyWith(weightHistory: updatedHistory);
    await InsightFeedService.instance.invalidateCache();
    notifyListeners();
    return entry;
  }

  Future<void> clearUserData() async {
    _logger.warning('Clearing all user data');
    try {
      await _userDao.deleteAllUsers();
    } catch (e, stackTrace) {
      _logger.severe('Failed to clear user data', e, stackTrace);
      throw Exception('Failed to clear user data: $e');
    }
    _currentProfile = null;
    await InsightFeedService.instance.invalidateCache();
    notifyListeners();
  }

  // policy: allow-public-api the unit every weight is shown in.
  Units get units => _currentProfile?.units ?? Units.metric;

  // policy: allow-public-api stored kilograms to the unit of the profile.
  double displayWeight(double kg) => UnitConverter.fromKg(kg, units);

  // policy: allow-public-api typed weights back to stored kilograms.
  double storedWeight(double shown) => UnitConverter.toKg(shown, units);

  String formatWeight(double weight) {
    if (_currentProfile == null) return weight.toString();

    return UnitConverter.formatWeight(weight, units.name);
  }

  // Method for testing to reset the service state
  void resetForTesting() {
    _currentProfile = null;
  }
}
