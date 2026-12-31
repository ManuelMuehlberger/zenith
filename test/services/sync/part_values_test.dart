import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/part_values.dart';

void main() {
  const columns = {'name': '', 'kg': null, 'kind': 'normal', 'done': 0};

  test('only what is not as usual is written', () {
    expect(
      written({'name': 'a', 'kg': 60.0, 'kind': 'normal', 'x': 1}, columns),
      {'name': 'a', 'kg': 60.0},
    );
    expect(
      written({'name': '', 'kg': null, 'kind': null, 'done': 0.0}, columns),
      isEmpty,
    );
  });

  test('what is left out is as usual', () {
    expect(filled({'kg': 60}, columns), {
      'name': '',
      'kg': 60,
      'kind': 'normal',
      'done': 0,
    });
    expect(filled(null, columns)['kind'], 'normal');
  });

  group('an app that does not know a field', () {
    test('sees only what it knows', () {
      expect(knownOf('plan/a/name', '{"name":"a","x":1}'), '{"name":"a"}');
      expect(knownOf('plan/a/name', '{"x":1}'), isNull);
      expect(knownOf('plan/a/newer', '{"x":1}'), isNull);
      expect(knownOf('newer/a', '{"x":1}'), isNull);
      expect(knownOf('plan/a/life', 'true'), 'true');
      expect(
        knownOf(
          'entry/e',
          '{"exerciseSlug":"s","in":"plan/a","sets":[{"id":"1","x":2}],"y":3}',
        ),
        '{"exerciseSlug":"s","in":"plan/a","sets":[{"id":"1"}]}',
      );
      expect(
        knownOf('workout/w/awards', '[{"id":"1","title":"t","x":2}]'),
        '[{"id":"1","title":"t"}]',
      );
    });

    test('keeps it when it changes the rest', () {
      expect(
        withUnknown('plan/a/name', '{"name":"b"}', '{"name":"a","x":1}'),
        '{"name":"b","x":1}',
      );
      // Its own field went back to the usual.
      expect(withUnknown('plan/a/name', null, '{"name":"a","x":1}'), '{"x":1}');
      expect(withUnknown('plan/a/name', null, '{"name":"a"}'), isNull);
      expect(
        withUnknown(
          'entry/e',
          '{"in":"plan/a","sets":[{"id":"1","targetReps":9},{"id":"2"}]}',
          '{"in":"plan/a","sets":[{"id":"1","targetReps":8,"x":2}],"y":3}',
        ),
        '{"in":"plan/a","sets":[{"id":"1","targetReps":9,"x":2},{"id":"2"}],'
        '"y":3}',
      );
      expect(
        withUnknown(
          'workout/w/awards',
          '[{"id":"1","title":"u"}]',
          '[{"id":"1","title":"t","x":2},{"id":"3"}]',
        ),
        '[{"id":"1","title":"u","x":2}]',
      );
      expect(
        withUnknown('weight/w', '{"value":71}', '{"unit":"st","value":70}'),
        '{"unit":"st","value":71}',
      );
    });

    test('does not keep what is gone', () {
      expect(withUnknown('entry/e', null, '{"in":"plan/a","x":1}'), isNull);
      expect(withUnknown('plan/a/life', 'true', null), 'true');
    });
  });

  group('a part that the app could not read', () {
    const time = '2026-01-01T10:00:00.000';
    const right = <String, Object?>{
      'plan/a/life': true,
      'plan/a/name': {
        'name': 'a',
        'newer': [1],
      },
      'plan/a/newer': 5,
      'newer/a': [1],
      'weight/w': {'timestamp': time, 'value': 70},
      'switch/w/$time/a/b': <String, Object?>{},
      'order/plans/': ['a'],
      'order/folders': <Object?>[],
      'machine/main/leg-press': {'loadsPlates': 1},
      'workout/w/time': {'startedAt': time},
      'entry/e': {
        'in': 'plan/a',
        'exerciseSlug': 's',
        'sets': [
          {'id': '1', 'targetWeight': 2.5},
        ],
      },
    };
    right.forEach((key, value) {
      test('is not $key', () => checkPart(key, value));
    });
    test('is never one that is gone', () => checkPart('entry/e', null));

    const wrong = <(String, Object?)>[
      ('plan', true),
      ('plan//name', {'name': 'a'}),
      ('plan/a/life', false),
      ('plan/a/name', 'a'),
      ('plan/a/name', {'name': 5}),
      ('weight/w', {'timestamp': time, 'value': 'a'}),
      ('weight/w', {'timestamp': 'yesterday', 'value': 70}),
      ('weight/w', {'value': 70}),
      ('weight/w/x', {'timestamp': time, 'value': 70}),
      ('switch/w/yesterday/a/b', <String, Object?>{}),
      ('switch/w', <String, Object?>{}),
      ('order/folders', [1]),
      ('order/folders', 'a'),
      ('workout/w/mood', {'mood': 2.5}),
      ('workout/w/time', {'startedAt': ''}),
      ('workout/w/awards', {'id': 1}),
      (
        'workout/w/awards',
        [
          {'title': 'a'},
        ],
      ),
      ('entry/e', {'in': 'plan/a', 'sets': 5}),
      ('entry/e', {'in': 'plan/a'}),
      ('entry/e', {'in': 'folder/a', 'sets': <Object?>[]}),
      ('entry/e', {'in': 5, 'sets': <Object?>[]}),
      (
        'entry/e',
        {
          'in': 'plan/a',
          'sets': [
            {'targetReps': 5},
          ],
        },
      ),
      (
        'entry/e',
        {
          'in': 'plan/a',
          'sets': [
            {'id': '1'},
            {'id': '1'},
          ],
        },
      ),
    ];
    for (final (key, value) in wrong) {
      test('is $key with $value', () {
        expect(() => checkPart(key, value), throwsFormatException);
      });
    }
  });
}
