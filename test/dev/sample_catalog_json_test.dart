import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_catalog_json.dart';
import 'package:zenith/dev/sample_history_json.dart';

void main() {
  test('the catalog knows every exercise of the history alike', () {
    final catalog = jsonDecode(sampleCatalogJson) as Map<String, dynamic>;
    final history = jsonDecode(sampleHistoryJson) as Map<String, dynamic>;
    final known = {
      for (final exercise in catalog['exercises'] as List)
        exercise['name']: exercise,
    };

    for (final exercise in history['exercises'] as List) {
      final entry = known[exercise['name']];

      expect(entry['main'], exercise['main']);
      expect(entry['helpers'], exercise['helpers']);
    }
  });
}
