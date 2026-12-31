import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `docs/sync.md` names a test for each safety rule. A test that gets another
/// name or goes has to be followed there.
void main() {
  test('every test that is named for a safety rule exists', () {
    final rows = File('docs/sync.md')
        .readAsLinesSync()
        .map((line) => line.split('|').map((cell) => cell.trim()).toList())
        .where((cells) => cells.length == 5 && cells[2].startsWith('`'))
        .toList();
    expect(rows.length, greaterThan(80));
    final sources = <String, String>{};
    for (final [_, rule, file, name, _] in rows) {
      final path = 'test/${file.replaceAll('`', '')}_test.dart';
      final source = sources[path] ??= File(path)
          .readAsStringSync()
          // Names that are written in two lines.
          .replaceAll(RegExp(r"'\s*\n\s*'"), '')
          .replaceAll(r"\'", "'");
      expect(source, contains(name), reason: '$rule: $path');
    }
  });
}
