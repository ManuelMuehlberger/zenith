import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/progress/progress_axis.dart';

void main() {
  test('folds leave every bar selectable and respect page boundaries', () {
    final axis = ProgressAxis.around(
      total: 50,
      chosen: 49,
      breaks: [9, 17, 49],
    );
    expect(axis.folds, {17, 49});
    for (var i = axis.first; i < axis.end; i++) {
      expect(axis.indexAt(axis.xOf(i, 300), 300), i);
    }
    final center = axis.foldCenter(17, 300);
    expect(axis.indexAt(center - 1, 300), 17);
    expect(axis.indexAt(center + 1, 300), 18);
    expect(axis.foldCenter(49, 300), greaterThan(axis.xOf(49, 300)));
    expect(
      ProgressAxis.around(total: 50, chosen: 0, breaks: [39]).folds,
      isEmpty,
    );
  });

  test('shows all times up to forty', () {
    final axis = ProgressAxis.around(total: 17, chosen: 16);

    expect((axis.first, axis.count, axis.isPaged), (0, 17, false));
    expect(axis.xOf(0, 330), 8);
    expect(axis.xOf(16, 330), 322);
  });

  test('of more times shows forty, with the chosen one among them', () {
    final latest = ProgressAxis.around(total: 104, chosen: 103);
    final kept = ProgressAxis.around(total: 104, chosen: 30, wanted: 24);
    final earlier = ProgressAxis.around(total: 104, chosen: 10, wanted: 64);
    final later = ProgressAxis.around(total: 104, chosen: 90, wanted: 0);

    expect((latest.first, latest.end, latest.isPaged), (64, 104, true));
    expect(kept.first, 24);
    expect(earlier.first, 10);
    expect((later.first, later.end), (51, 91));
    expect(latest.shows(63), isFalse);
  });

  test('finds the time under a finger', () {
    final axis = ProgressAxis.around(total: 104, chosen: 103);

    expect(axis.indexAt(-20, 330), 64);
    expect(axis.indexAt(400, 330), 103);
    for (var i = axis.first; i < axis.end; i++) {
      expect(axis.indexAt(axis.xOf(i, 330), 330), i);
    }
  });

  test('keeps bars apart and no wider than sixteen', () {
    expect(ProgressAxis.around(total: 2, chosen: 1).barWidth(330), 16);
    final many = ProgressAxis.around(total: 40, chosen: 39);
    expect(many.barWidth(330), closeTo(314 / 39 - 314 / 39 * 0.35, 0.01));
    expect(many.barWidth(260), greaterThanOrEqualTo(1));
  });

  test('puts a single time at the end', () {
    final axis = ProgressAxis.around(total: 1, chosen: 0);

    expect((axis.xOf(0, 330), axis.indexAt(10, 330)), (322, 0));
    expect(axis.barWidth(330), 16);
  });
}
