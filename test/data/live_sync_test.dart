import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/live_sync.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/live_card.dart';

import '../helpers/fake_phone.dart';

LiveCard _card(String title) => LiveCard(
  workoutId: 'w',
  startedAt: DateTime(2026),
  sets: const [1],
  steps: [
    LiveStep(kind: LiveKind.set, title: title, setId: 'a', faces: const {}),
  ],
);

CoverSpec _cover([CoverColor color = CoverColor.steel]) => CoverSpec(
  style: CoverStyle.rings,
  color: color,
  exercises: const [
    CoverExercise(family: CoverFamily.chest, sets: 3, firstReps: 8),
  ],
);

void main() {
  late FakePhone phone;
  late ({
    LiveCard card,
    CoverSpec cover,
    bool vibrate,
    bool sound,
    int applied,
  })?
  now;
  late List<LiveTap> applied;
  Object? refusal;

  LiveSync sync({DrawCover? drawCover}) {
    final created = LiveSync(
      live: phone,
      read: () => now,
      apply: (tap) async {
        if (refusal case final refusal?) throw refusal;
        applied.add(tap);
      },
      drawCover: drawCover,
    );
    addTearDown(created.dispose);
    return created;
  }

  void show(String title, {CoverSpec? cover}) => now = (
    card: _card(title),
    cover: cover ?? _cover(),
    vibrate: true,
    sound: false,
    applied: 2,
  );

  setUp(() {
    phone = FakePhone();
    applied = [];
    refusal = null;
    show('one');
  });

  test('sends what changed, and only that', () async {
    final live = sync()..refresh();
    await pumpEventQueue();
    live.refresh();
    await pumpEventQueue();
    expect(phone.shown, hasLength(1));
    expect((phone.card!['applied'], phone.card!['vibrate']), (2, true));

    show('two');
    live.refresh();
    await pumpEventQueue();
    expect(phone.step['title'], 'two');

    now = null;
    live
      ..refresh()
      ..refresh();
    await pumpEventQueue();
    live.refresh();
    await pumpEventQueue();
    expect(phone.shown, hasLength(3));
    expect(phone.card, isNull);
  });

  test('sends the same again when asked to', () async {
    final live = sync()..refresh();
    await pumpEventQueue();

    live.refreshAlways();
    await pumpEventQueue();

    expect(phone.shown, hasLength(2));
  });

  test('waits while a value is being turned', () async {
    final live = sync();
    for (final title in ['a', 'b', 'c']) {
      show(title);
      live.refreshSoon();
    }
    await pumpEventQueue();
    expect(phone.shown, isEmpty);

    await Future<void>.delayed(const Duration(milliseconds: 450));

    expect(phone.shown, hasLength(1));
    expect(phone.step['title'], 'c');
  });

  test('a card that could not be shown is sent again', () async {
    phone.failure = StateError('no');
    final live = sync()..refresh();
    await pumpEventQueue();
    phone.failure = null;

    live.refresh();
    await pumpEventQueue();

    expect(phone.shown, hasLength(1));
  });

  test('the cover is drawn once and named after what it shows', () async {
    var drawn = 0;
    final live = sync(drawCover: (_) async => Uint8List(++drawn))..refresh();
    await pumpEventQueue();
    final first = phone.card!['cover'];
    show('two');
    live.refresh();
    await pumpEventQueue();

    expect(drawn, 1);
    expect(phone.card!['cover'], first);
    expect(phone.covers.keys, [first]);

    show('two', cover: _cover(CoverColor.values.last));
    live.refresh();
    await pumpEventQueue();
    expect(drawn, 2);
    expect(phone.card!['cover'], isNot(first));
  });

  test('the next workout sends its cover, also when it is the same', () async {
    final live = sync(drawCover: (_) async => Uint8List(1))..refresh();
    await pumpEventQueue();
    final workout = now;
    now = null;
    live.refresh();
    await pumpEventQueue();
    now = workout;
    live.refresh();
    await pumpEventQueue();

    expect(phone.covers.keys, [phone.card!['cover']]);
  });

  test('without a cover the card is shown all the same', () async {
    sync(drawCover: (_) async => throw StateError('no picture')).refresh();
    await pumpEventQueue();

    expect(phone.shown, hasLength(1));
    expect(phone.card!['cover'], isNull);
  });

  Map<String, Object?> tap(int number) => {
    'n': number,
    'workout': 'w',
    'do': 'skip',
    'exercise': 'e',
    'set': 'a',
    'at': 0,
  };

  test('taps are applied in their order', () async {
    phone.queue = [tap(3), tap(4)];

    await sync().catchUp();

    expect([for (final tap in applied) tap.number], [3, 4]);
  });

  test('one that is refused holds back the later ones', () async {
    phone.queue = [tap(3), tap(4)];
    refusal = Exception('full');
    final live = sync();
    await expectLater(live.catchUp(), throwsException);
    expect(applied, isEmpty);

    refusal = null;
    await live.catchUp();
    expect(applied, hasLength(2));
  });

  test('one that fails for good is passed over', () async {
    phone.queue = [tap(3), tap(4)];
    refusal = ArgumentError('mistake');

    await sync().catchUp();

    expect(applied, isEmpty);
  });

  test('one that cannot be read is passed over', () async {
    phone.queue = [
      {'n': 'x'},
      tap(4),
    ];

    await sync().catchUp();

    expect(applied.single.number, 4);
  });

  test('nothing is sent after the end', () async {
    sync()
      ..refreshSoon()
      ..refresh()
      ..dispose();
    await pumpEventQueue();

    expect(phone.shown, isEmpty);
  });
}
