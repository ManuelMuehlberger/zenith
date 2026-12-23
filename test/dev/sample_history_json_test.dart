import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_history_json.dart';

void main() {
  test('the sample history equals the file in docs', () {
    final file = File('docs/design/data/sample_history.json');

    expect(jsonDecode(sampleHistoryJson), jsonDecode(file.readAsStringSync()));
  });
}
