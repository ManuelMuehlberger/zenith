import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/later_writer.dart';

void main() {
  testWidgets('gathers small changes into one write', (tester) async {
    final written = <int>[];
    final writer = LaterWriter<int>((value) async => written.add(value));

    writer
      ..put(1, gather: true)
      ..put(2, gather: true);
    expect(writer.busy, isTrue);
    expect(written, isEmpty);
    await tester.pump(LaterWriter.pause);

    expect(writer.busy, isFalse);
    expect(written, [2]);
  });

  test('a later value waits for the write before it', () async {
    final written = <int>[];
    final gate = Completer<void>();
    final writer = LaterWriter<int>((value) async {
      if (value == 1) await gate.future;
      written.add(value);
    });

    writer.put(1);
    await pumpEventQueue();
    writer.put(2);
    expect(written, isEmpty);
    gate.complete();
    await writer.flush();

    expect(written, [1, 2]);
  });

  testWidgets('keeps a failed value and tries again when left', (tester) async {
    var failing = 2;
    var failures = 0;
    final written = <int>[];
    final writer = LaterWriter<int>((value) async {
      if (failing-- > 0) throw StateError('no');
      written.add(value);
    }, onFailed: () => failures++);

    writer.put(1);
    final done = writer.finish();
    await tester.pump(LaterWriter.retryAfter);

    expect(await done, isTrue);
    expect(written, [1]);
    expect(failures, 2);
  });

  test('a dropped value is not written', () async {
    final written = <int>[];
    final writer = LaterWriter<int>((value) async => written.add(value))
      ..put(1, gather: true)
      ..drop();

    expect(await writer.flush(), isTrue);
    expect(written, isEmpty);
  });
}
