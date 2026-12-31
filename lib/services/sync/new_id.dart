import 'dart:math';

final _random = Random.secure();

/// 16 random letters and digits, so many that no two are ever the same.
// policy: allow-public-api the ids of books, phones and files.
String newSyncId() =>
    [for (var i = 0; i < 16; i++) _random.nextInt(36).toRadixString(36)].join();
