import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/reorder_service.dart';

void main() {
  test('toggling switches reorder mode and notifies', () {
    final service = ReorderService.instance;
    final modes = <bool>[];
    void record() => modes.add(service.isReorderMode);
    service.addListener(record);
    addTearDown(() => service.removeListener(record));

    service
      ..toggleReorderMode()
      ..toggleReorderMode();

    expect(modes, [true, false]);
  });
}
