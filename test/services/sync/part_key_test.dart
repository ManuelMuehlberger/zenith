import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/part_key.dart';

void main() {
  test('a key gives its words back, whatever is in them', () {
    for (final id in ['a', 'health:1/2', '100%', '%2F', 'a%252Fb', 'ü x']) {
      final key = partKey(['weight', id, 'time']);
      expect(wordsOf(key), ['weight', id, 'time']);
      expect(rootOf(key), partKey(['weight', id]));
      expect(kindOf(key), 'weight');
    }
  });

  test('a row names its root and its lists', () {
    expect(rootOf('plan/a/name'), 'plan/a');
    expect(rootOf('plan/a'), 'plan/a');
    expect(lifeOf('plan/a'), 'plan/a/life');
    expect(orderKey(foldersList), 'order/folders');
    expect(orderKey(plansList(null)), 'order/plans/');
    expect(orderKey(plansList('f')), 'order/plans/f');
    expect(orderKey(entriesList('plan/a')), 'order/entries/plan/a');
  });
}
