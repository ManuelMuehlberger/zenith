import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_insights_json.dart';

void main() {
  test('the expected numbers equal the file in docs', () {
    final file = File('docs/design/data/expected_insights.json');

    expect(jsonDecode(sampleInsightsJson), jsonDecode(file.readAsStringSync()));
  });
}
