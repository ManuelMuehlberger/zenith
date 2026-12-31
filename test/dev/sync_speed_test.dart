import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/dev/folder_place.dart';
import 'package:zenith/dev/sync_speed.dart';
import 'package:zenith/services/sync/book_lock.dart';
import 'package:zenith/services/sync/place.dart';

import '../helpers/test_database.dart' show quickDatabaseFactory;

const _quick = Hardness(memory: 8, rounds: 1);

/// Set this for the real thing, which takes long.
const _years = int.fromEnvironment('YEARS');

void main() {
  late Directory folder;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = quickDatabaseFactory;
    folder = Directory.systemTemp.createTempSync('zenith_speed');
  });
  tearDown(() {
    if (folder.existsSync()) folder.deleteSync(recursive: true);
  });

  test('measures with files of its own, and leaves none', () async {
    final found = <Speed>[];
    await SyncSpeed(folder, years: _years, hardness: _quick).run(found.add);

    if (_years > 0) {
      for (final (:what, :time, :still, :found) in found) {
        // Asked for by hand.
        // ignore: avoid_print
        print('$what: $time, still $still, $found');
      }
    }
    expect(found.last.found, 'yes');
    expect(found.map((one) => one.found), isNot(contains('NO')));
    expect(folder.existsSync(), isFalse);
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('shows what it finds', (tester) async {
    await tester.pumpWidget(
      SyncSpeedApp(years: const [0], folder: folder, hardness: _quick),
    );
    for (var i = 0; i < 20000 && !tester.any(find.text('Done')); i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 1));
    }
    expect(find.text('Done'), findsOneWidget);
    expect(find.textContaining('both the same'), findsOneWidget);
  });

  test('a folder is a place like any other', () async {
    final place = FolderPlace(folder.path);
    await expectLater(
      place.read('none'),
      throwsA(
        isA<PlaceError>().having((e) => e.problem, '', PlaceProblem.gone),
      ),
    );
    await place.delete('none');
    expect(await place.list(), isEmpty);
  });
}
