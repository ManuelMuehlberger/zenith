import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith/services/database_service.dart';

void main() {
  test('clearAllData removes what earlier versions stored', () async {
    SharedPreferences.setMockInitialValues({
      'workouts': ['{}'],
      'active_workout': '{}',
      'app_settings': '{}',
      'unrelated': true,
    });

    await DatabaseService.instance.clearAllData();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {'unrelated'});
  });
}
