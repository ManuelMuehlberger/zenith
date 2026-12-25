import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the smoke test of the CI image names files that exist', () {
    final script = File('scripts/ci_image_smoke_test.sh').readAsStringSync();
    final named = RegExp(r'test/\S+_test\.dart').allMatches(script);

    expect(named, isNotEmpty);
    for (final match in named) {
      expect(File(match[0]!).existsSync(), isTrue, reason: match[0]);
    }
  });
}
