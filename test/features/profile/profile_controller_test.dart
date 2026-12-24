import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/profile/profile_controller.dart';

import 'profile_harness.dart';

void main() {
  late TestProfileStore store;
  var failed = 0;

  ProfileController controller() =>
      ProfileController(store, onWriteFailed: () => failed++);

  setUp(() {
    store = TestProfileStore();
    failed = 0;
  });

  test('shows changes at once and writes them in order', () async {
    store.gate = Completer<void>();
    final profile = controller()
      ..apply((p) => p.copyWith(weeklyGoal: 4))
      ..apply((p) => p.copyWith(restSeconds: p.restSeconds + 15))
      ..apply((p) => p.copyWith(restSeconds: p.restSeconds + 15));

    expect(profile.profile.weeklyGoal, 4);
    expect(profile.profile.restSeconds, 150);
    expect(store.saved, isEmpty);
    store.gate!.complete();
    await pumpEventQueue();

    expect([for (final p in store.saved) p.restSeconds], [120, 135, 150]);
    expect(profile.profile.restSeconds, 150);
    profile.dispose();
  });

  test('a failed write shows the stored value and stays out', () async {
    final profile = controller();
    store.fails = true;
    profile.apply((p) => p.copyWith(weeklyGoal: 6));
    await pumpEventQueue();

    expect(failed, 1);
    expect(profile.failures, 1);
    expect(profile.profile.weeklyGoal, 3);

    store.fails = false;
    profile.apply((p) => p.copyWith(vibrate: false));
    await pumpEventQueue();

    expect(store.profile!.weeklyGoal, 3);
    expect(store.profile!.vibrate, isFalse);
    profile.dispose();
  });

  test('goes on writing after it was disposed', () async {
    store.gate = Completer<void>();
    controller()
      ..apply((p) => p.copyWith(weeklyGoal: 5))
      ..dispose();

    store.gate!.complete();
    await pumpEventQueue();

    expect(store.profile!.weeklyGoal, 5);
  });

  test('writes a second visit after the first', () async {
    store.gate = Completer<void>();
    controller()
      ..apply((p) => p.copyWith(weeklyGoal: 5))
      ..dispose();
    final second = controller()..apply((p) => p.copyWith(vibrate: false));

    store.gate!.complete();
    await pumpEventQueue();

    expect(store.profile!.weeklyGoal, 5);
    expect(store.profile!.vibrate, isFalse);
    second.dispose();
  });

  test('tells when the store changes elsewhere', () async {
    final profile = controller();
    var told = 0;
    profile.addListener(() => told++);

    await store.save(store.profile!.copyWith(name: 'Sam'));

    expect(told, 1);
    expect(profile.profile.name, 'Sam');
    profile.dispose();
  });

  test('has an empty profile while there is none', () async {
    store.profile = null;
    final profile = controller()..apply((p) => p.copyWith(weeklyGoal: 5));
    await pumpEventQueue();

    expect(profile.profile.name, isEmpty);
    expect(store.saved, isEmpty);
    profile.dispose();
  });
}
