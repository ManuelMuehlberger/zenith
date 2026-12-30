import '../../models/gym.dart';
import '../../models/user_data.dart';
import 'base_dao.dart';
import 'gym_dao.dart';
import 'weight_entry_dao.dart';

class UserDao extends BaseDao<UserData> {
  UserDao() : super('UserDao');

  final WeightEntryDao _weightEntryDao = WeightEntryDao();

  @override
  String get tableName => 'UserData';

  @override
  UserData fromMap(Map<String, dynamic> map) {
    return UserData.fromMap(map);
  }

  @override
  Map<String, dynamic> toMap(UserData userData) => userData.toMap();

  /// The settings of the gym the profile trains in.
  Future<Gym> readGym() async => const GymDao().read(await database);

  /// Writes a user, adds or updates the entries of their weight history and
  /// writes the [gym] if given, all in one transaction.
  Future<void> saveWithWeightHistory(UserData user, {Gym? gym}) async {
    final db = await database;
    await db.transaction((txn) async {
      await upsert(txn, toMap(user));
      if (gym != null) await const GymDao().write(txn, gym);
      // A restored backup without a profile can hold body weights. They belong
      // to the profile that is set up then.
      await txn.rawUpdate(
        'UPDATE ${_weightEntryDao.tableName} SET userDataId = ? '
        'WHERE userDataId NOT IN (SELECT id FROM $tableName)',
        [user.id],
      );
      for (final entry in user.weightHistory) {
        await _weightEntryDao.upsert(txn, {
          ..._weightEntryDao.toMap(entry),
          'userDataId': user.id,
        });
      }
    });
  }
}
