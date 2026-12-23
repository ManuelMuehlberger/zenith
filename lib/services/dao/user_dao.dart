import '../../models/user_data.dart';
import 'base_dao.dart';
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

  /// Writes a user and adds or updates the entries of their weight history,
  /// all in one transaction.
  Future<void> saveWithWeightHistory(UserData user) async {
    final db = await database;
    await db.transaction((txn) async {
      await upsert(txn, toMap(user));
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

  /// Deletes all users with their weight entries.
  Future<void> deleteAllUsers() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(_weightEntryDao.tableName);
      await txn.delete(tableName);
    });
  }
}
