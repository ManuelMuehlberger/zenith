import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../constants/app_constants.dart';
import '../models/gym.dart';
import '../models/user_data.dart';
import 'dao/user_dao.dart';
import 'dao/weight_entry_dao.dart';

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

  Gym _currentGym = Gym();

  /// The settings of the gym, loaded and saved with the profile.
  Gym get currentGym => _currentGym;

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
    final gym = await _userDao.readGym();
    _currentProfile = users.isEmpty
        ? null
        : await _withStoredWeights(users.first);
    _currentGym = gym;
    _logger.info('Loaded profile: ${_currentProfile?.id ?? 'none'}');
    notifyListeners();
  }

  /// Stores the body weight of the day of [timestamp]. It replaces what was
  /// entered on that day, but not what came from the health app.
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
    notifyListeners();
  }

  /// Makes [entries] all there is of the local [day], also of what came from
  /// the health app.
  Future<void> putWeightsOfDay(DateTime day, List<WeightEntry> entries) async {
    final profile = _currentProfile;
    if (profile == null) {
      throw StateError('No user profile loaded');
    }
    final history = await _weightEntryDao.putDay(profile.id, day, entries);
    _currentProfile = profile.copyWith(weightHistory: history);
    notifyListeners();
  }

  /// Stores what was read from the health app of the phone.
  Future<void> keepHealthWeights(
    List<WeightEntry> found, {
    Iterable<String> gone = const [],
  }) async {
    final profile = _currentProfile;
    if (profile == null) {
      throw StateError('No user profile loaded');
    }
    final history = await _weightEntryDao.keepHealthWeights(
      profile.id,
      found,
      gone: gone,
    );
    _currentProfile = profile.copyWith(weightHistory: history);
    notifyListeners();
  }

  Future<UserData> _withStoredWeights(UserData profile) async =>
      profile.copyWith(
        weightHistory: await _weightEntryDao.getWeightEntriesByUserId(
          profile.id,
        ),
      );

  /// Also saves the [gym] if given, together with the profile or not at all.
  Future<void> saveUserProfile(UserData profile, {Gym? gym}) async {
    _logger.info('Saving user profile for id: ${profile.id}');
    if (profile.name.trim().isEmpty) {
      _logger.warning('User name is empty');
      throw ArgumentError('User name cannot be empty');
    }

    try {
      await _userDao.saveWithWeightHistory(profile, gym: gym);
      // The stored history can have entries that this copy does not.
      _currentProfile = await _withStoredWeights(profile);
      _currentGym = gym ?? _currentGym;
    } catch (e, stackTrace) {
      _logger.severe('Failed to save user profile', e, stackTrace);
      throw Exception('Failed to save user profile: $e');
    }
    notifyListeners();
  }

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
    notifyListeners();
    return entry;
  }

  // policy: allow-public-api the unit every weight is shown in.
  Units get units => _currentProfile?.units ?? Units.metric;

  // Method for testing to reset the service state
  void resetForTesting() {
    _currentProfile = null;
    _currentGym = Gym();
  }
}
