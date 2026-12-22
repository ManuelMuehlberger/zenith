import 'package:logging/logging.dart';
import 'package:sqflite/sqflite.dart';
import '../../services/database_helper.dart';

/// Abstract base class for all Data Access Objects (DAOs)
/// Provides common CRUD operations to reduce boilerplate code
abstract class BaseDao<T> {
  /// The database helper instance
  final DatabaseHelper _dbHelper = DatabaseHelper();
  final Logger logger;

  BaseDao(String loggerName) : logger = Logger(loggerName);

  /// The name of the database table this DAO operates on
  String get tableName;

  /// Converts a database row (Map) to the model object
  T fromMap(Map<String, dynamic> map);

  /// Converts a model object to a database row (Map)
  Map<String, dynamic> toMap(T model);

  /// Gets the database instance
  Future<Database> get database async => await _dbHelper.database;

  /// Inserts a new record into the database
  Future<int> insert(T model) async {
    final db = await database;
    logger.fine('Inserting a new record into $tableName');
    try {
      final id = await db.insert(
        tableName,
        toMap(model),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      logger.fine('Record inserted with id: $id');
      return id;
    } catch (e) {
      logger.severe('Failed to insert record into $tableName: $e');
      rethrow;
    }
  }

  /// Retrieves all records from the database
  Future<List<T>> getAll() async {
    final db = await database;
    logger.fine('Retrieving all records from $tableName');
    try {
      final List<Map<String, dynamic>> maps = await db.query(tableName);
      final results = maps.map((map) => fromMap(map)).toList();
      logger.fine('Retrieved ${results.length} records from $tableName');
      return results;
    } catch (e) {
      logger.severe('Failed to get all records from $tableName: $e');
      rethrow;
    }
  }

  /// Retrieves a record by its ID
  Future<T?> getById(String id) async {
    final db = await database;
    logger.fine('Retrieving record with id $id from $tableName');
    try {
      final List<Map<String, dynamic>> maps = await db.query(
        tableName,
        where: 'id = ?',
        whereArgs: [id],
      );

      if (maps.isNotEmpty) {
        logger.fine('Record with id $id found in $tableName');
        return fromMap(maps.first);
      }
      logger.fine('Record with id $id not found in $tableName');
      return null;
    } catch (e) {
      logger.severe('Failed to get record with id $id from $tableName: $e');
      rethrow;
    }
  }

  /// Updates a record in the database
  Future<int> update(T model, {String idColumn = 'id'}) async {
    final db = await database;
    final map = toMap(model);

    final id = map[idColumn];
    logger.fine('Updating record with $idColumn $id in $tableName');
    map.remove(idColumn);

    try {
      final count = await db.update(
        tableName,
        map,
        where: '$idColumn = ?',
        whereArgs: [id],
      );
      logger.fine('Updated $count record(s) in $tableName');
      return count;
    } catch (e) {
      logger.severe(
        'Failed to update record with $idColumn $id in $tableName: $e',
      );
      rethrow;
    }
  }

  /// Updates several records, or none if one of the updates fails.
  Future<void> updateAll(List<T> models) async {
    final db = await database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final model in models) {
        final map = toMap(model);
        batch.update(tableName, map, where: 'id = ?', whereArgs: [map['id']]);
      }
      await batch.commit(noResult: true);
    });
  }

  /// Updates the row of [map], or inserts it if there is none.
  Future<void> upsert(DatabaseExecutor db, Map<String, dynamic> map) async {
    final updated = await db.update(
      tableName,
      map,
      where: 'id = ?',
      whereArgs: [map['id']],
    );
    if (updated == 0) {
      await db.insert(tableName, map);
    }
  }

  /// Deletes a record from the database
  Future<int> delete(String id, {String idColumn = 'id'}) async {
    final db = await database;
    logger.fine('Deleting record with $idColumn $id from $tableName');
    try {
      final count = await db.delete(
        tableName,
        where: '$idColumn = ?',
        whereArgs: [id],
      );
      logger.fine('Deleted $count record(s) from $tableName');
      return count;
    } catch (e) {
      logger.severe(
        'Failed to delete record with $idColumn $id from $tableName: $e',
      );
      rethrow;
    }
  }

  /// Deletes all records from the table
  Future<int> deleteAll() async {
    final db = await database;
    logger.warning('Deleting all records from $tableName');
    return db.delete(tableName);
  }

  /// SQLite on Android 11 and older accepts at most 999 arguments per query.
  static const int _maxArguments = 900;

  /// Retrieves the records whose [column] is one of [values]. A long history
  /// needs several queries, so [orderBy] only holds within one [column] value.
  Future<List<T>> getWhereIn(
    String column,
    List<String> values, {
    String? orderBy,
  }) async {
    final db = await database;
    final results = <T>[];
    for (var start = 0; start < values.length; start += _maxArguments) {
      final chunk = values.skip(start).take(_maxArguments).toList();
      final placeholders = List.filled(chunk.length, '?').join(', ');
      final rows = await db.query(
        tableName,
        where: '$column IN ($placeholders)',
        whereArgs: chunk,
        orderBy: orderBy,
      );
      results.addAll(rows.map(fromMap));
    }
    logger.fine(
      'Retrieved ${results.length} records for ${values.length} values '
      'of $column from $tableName',
    );
    return results;
  }
}
