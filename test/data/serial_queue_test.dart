import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/serial_queue.dart';

void main() {
  test('changes run one after the other, also after a failed one', () async {
    final queue = SerialQueue();
    final events = <String>[];
    final gate = Completer<void>();

    final first = queue.run(() async {
      await gate.future;
      events.add('first');
      throw StateError('refused');
    });
    final second = queue.run(() async {
      events.add('second');
      return 2;
    });
    final failed = expectLater(first, throwsStateError);
    gate.complete();

    await failed;
    expect(await second, 2);
    expect(events, ['first', 'second']);
  });

  test('a change that throws at once gives a failed future', () async {
    final queue = SerialQueue();

    final result = queue.run<void>(() => throw StateError('refused'));

    await expectLater(result, throwsStateError);
    expect(await queue.run(() async => 1), 1);
  });
}
