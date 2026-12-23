import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/app_startup_service.dart';

void main() {
  group('AppStartupService', () {
    test('prepares notifications, also when they are unavailable', () async {
      var callbacks = 0;
      final service = AppStartupService(
        initializeNotifications: () async => throw StateError('denied'),
        initializeNotificationCallback: () => callbacks++,
      );

      await service.initializeNotifications();

      expect(callbacks, 1);
    });

    test('there is one instance', () {
      expect(AppStartupService.instance, same(AppStartupService.instance));
    });

    test('registers the notification action after the setup', () async {
      final steps = <String>[];
      final service = AppStartupService(
        initializeNotifications: () async => steps.add('notifications'),
        initializeNotificationCallback: () => steps.add('callback'),
      );

      await service.initializeNotifications();

      expect(steps, ['notifications', 'callback']);
    });
  });
}
