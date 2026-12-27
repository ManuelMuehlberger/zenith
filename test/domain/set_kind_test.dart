import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/plan.dart';

SetEntry _set(SetKind kind, [double kg = 0]) =>
    SetEntry.strength(reps: 8, kg: kg, kind: kind);

const _kinds = [
  SetKind.warmUp,
  SetKind.warmUp,
  SetKind.normal,
  SetKind.normal,
  SetKind.windDown,
];

void main() {
  test('a warm-up counts for nothing, a wind-down as volume only', () {
    expect(
      [for (final kind in SetKind.values) (kind.isCounted, kind.isMeasured)],
      [(false, false), (true, true), (true, false)],
    );
    final sets = [for (final kind in SetKind.values) _set(kind)];
    expect(countedSets(sets).map((set) => set.kind), [
      SetKind.normal,
      SetKind.windDown,
    ]);
    expect(measuredSets(sets).map((set) => set.kind), [SetKind.normal]);
  });

  test('short texts are about the normal sets, else about all', () {
    final warmUps = [_set(SetKind.warmUp)];

    expect(shownSets([...warmUps, _set(SetKind.normal)]), hasLength(1));
    expect(shownSets(warmUps), warmUps);
    final windDown = _set(SetKind.windDown);
    expect(shownSets([...warmUps, windDown]), [windDown]);
  });

  test('what is stored is read back, anything else as normal', () {
    for (final kind in SetKind.values) {
      expect(SetKind.read(kind.name), kind);
    }
    expect(SetKind.read(null), SetKind.normal);
    expect(SetKind.read('dropSet'), SetKind.normal);
  });

  test('only normal sets are numbered', () {
    List<String> all(String Function(List<SetKind>, int) words) => [
      for (var i = 0; i < _kinds.length; i++) words(_kinds, i),
    ];

    expect(all(setName), [
      'Warm-up 1',
      'Warm-up 2',
      'Set 1',
      'Set 2',
      'Wind-down',
    ]);
    expect(all(setPlace), [
      'Warm-up',
      'Warm-up',
      'Set 1 of 2',
      'Set 2 of 2',
      'Wind-down',
    ]);
    expect(all(setWords), [
      'warm-up',
      'warm-up',
      'set 1',
      'set 2',
      'wind-down',
    ]);
    expect([for (var i = 0; i < 5; i++) setNumber(_kinds, i)], [1, 2, 1, 2, 1]);
  });

  test('last time is matched by kind and number within the kind', () {
    final last = [
      _set(SetKind.warmUp, 40),
      _set(SetKind.normal, 80),
      _set(SetKind.normal, 85),
    ];

    expect(sameSetOf(last, _kinds, 0)?.kg, 40);
    expect(sameSetOf(last, _kinds, 1), isNull);
    expect(sameSetOf(last, _kinds, 2)?.kg, 80);
    expect(sameSetOf(last, _kinds, 3)?.kg, 85);
    expect(sameSetOf(last, _kinds, 4), isNull);
  });

  test('a new set goes after the last normal one, before a wind-down', () {
    final sets = [
      _set(SetKind.warmUp, 40),
      _set(SetKind.normal, 80),
      _set(SetKind.windDown, 50),
    ];

    final more = withNewSet(sets, fallback: sets.first);

    expect(
      [for (final set in more) (set.kind, set.kg)],
      [
        (SetKind.warmUp, 40),
        (SetKind.normal, 80),
        (SetKind.normal, 80),
        (SetKind.windDown, 50),
      ],
    );
    expect(placeOfNewSet([SetKind.warmUp, SetKind.windDown]), 1);
    expect(placeOfNewSet([SetKind.warmUp]), 1);
    expect(withNewSet(const [], fallback: sets.first).single.kg, 40);
  });

  test('where a set joins a running exercise', () {
    const kinds = [SetKind.warmUp, SetKind.normal, SetKind.normal];
    int place(SetKind kind, List<bool> open) =>
        placeOfAddedSet(kinds, kind, open: open);

    expect(place(SetKind.warmUp, [false, false, true]), 2);
    expect(place(SetKind.warmUp, [true, true, true]), 1);
    expect(place(SetKind.warmUp, [false, false, false]), 3);
    expect(place(SetKind.windDown, [true, true, true]), 3);
    expect(place(SetKind.normal, [true, true, true]), 3);
    expect(
      placeOfAddedSet(
        [SetKind.normal, SetKind.windDown],
        SetKind.warmUp,
        open: [false, true],
      ),
      1,
    );
  });
}
