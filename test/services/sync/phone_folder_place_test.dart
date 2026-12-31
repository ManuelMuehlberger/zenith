import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/phone_folder_place.dart';
import 'package:zenith/services/sync/phone_folders.dart';
import 'package:zenith/services/sync/place.dart';

import 'fake_folders.dart';
import 'place_contract.dart';

Matcher failsWith(PlaceProblem problem) =>
    throwsA(isA<PlaceError>().having((it) => it.problem, 'problem', problem));

/// Never answers.
class _Stuck implements PhoneFolders {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Completer<FolderListing>().future;
}

void main() {
  late Directory cloud;
  late FakeFolders folders;
  setUp(() {
    cloud = Directory.systemTemp.createTempSync('zenith_cloud');
    folders = FakeFolders(cloud);
    addTearDown(() {
      if (cloud.existsSync()) cloud.deleteSync(recursive: true);
    });
  });

  PhoneFolderPlace open(String address, {List<String>? renewed}) =>
      PhoneFolderPlace(
        folders,
        'bookmark 1',
        mark: PhoneFolderPlace.markIn(address),
        onRenewed: (bookmark) async => renewed?.add(bookmark),
      );

  Future<PhoneFolderPlace> marked() async => open(await open('').leaveMark());

  final bytes = Uint8List.fromList([1, 2, 3]);

  group('holds the contract of a place', () => holdsPlaceContract(marked));

  test('a folder without its mark never looks empty', () async {
    final place = await marked();
    await place.write('a.zen', bytes);
    final mark = folders.cloud.listSync().singleWhere(
      (file) => file.path.contains('/place.'),
    );

    // The account was changed, or nothing has arrived yet.
    folders.hidden.add(mark.uri.pathSegments.last);
    await expectLater(place.list(), failsWith(PlaceProblem.gone));
    folders.hidden.clear();
    expect((await place.list()).single.name, 'a.zen');

    // Another folder took its place.
    cloud.deleteSync(recursive: true);
    await expectLater(place.list(), failsWith(PlaceProblem.gone));
    cloud.createSync();
    await expectLater(place.list(), failsWith(PlaceProblem.gone));
    final other = await marked();
    expect(await other.list(), isEmpty);
    await expectLater(place.list(), failsWith(PlaceProblem.gone));
  });

  test('all phones use the mark that is there', () async {
    final address = await open('').leaveMark();
    expect(await open('').leaveMark(), address);
    expect(
      folders.calls.where((call) => call.startsWith('write')),
      hasLength(1),
    );

    // Two phones left one at once.
    File('${cloud.path}/place.0000000000000000.zen').createSync();
    expect(PhoneFolderPlace.markIn(await open('').leaveMark()), '0' * 16);
    expect(await open(address).list(), isEmpty);
  });

  test('a folder that is behind is not taken for a new one', () async {
    final address = await open('').leaveMark();
    await open(address).write('state.zen', bytes);
    folders.isBehind = true;
    final marks = [address, await open('').leaveMark()]..sort();
    expect(await open('').leaveMark(), marks.first);
    expect((await open(marks.first).list()).single.name, 'state.zen');
  });

  test('a mark that does not arrive makes no place', () async {
    for (final problem in [PlaceProblem.offline, PlaceProblem.full]) {
      folders.writeProblem = problem;
      await expectLater(open('').leaveMark(), failsWith(problem));
      expect(cloud.listSync(), isEmpty);
    }
  });

  test('a file that is not downloaded is there, without a size', () async {
    final place = await marked();
    await place.write('a.zen', bytes);
    folders.notDownloaded.add('a.zen');
    expect(await place.list(), [(name: 'a.zen', size: null)]);
    expect(await place.read('a.zen'), bytes);
  });

  test('takes over a new bookmark', () async {
    final address = await open('').leaveMark();
    final renewed = <String>[];
    final place = open(address, renewed: renewed);
    folders.isStale = true;
    await place.list();
    expect(renewed, ['bookmark 2']);
    await place.write('a.zen', bytes);
    expect(await place.read('a.zen'), bytes);
  });

  test('does not wait for ever', () async {
    final place = PhoneFolderPlace(
      _Stuck(),
      '',
      patience: const Duration(milliseconds: 1),
    );
    await expectLater(place.list(), failsWith(PlaceProblem.offline));
  });

  test(
    'leaves nothing beside the folder, and takes only plain names',
    () async {
      int left() => Directory.systemTemp
          .listSync()
          .where(
            (file) =>
                file.uri.pathSegments.any((it) => it.startsWith('folder')),
          )
          .length;
      final before = left();
      final place = await marked();
      await place.write('a.zen', bytes);
      await place.read('a.zen');
      await expectLater(place.read('b.zen'), failsWith(PlaceProblem.gone));
      expect(left(), before);
      for (final name in ['../a.zen', '.hidden', 'a/b']) {
        await expectLater(place.read(name), failsWith(PlaceProblem.strange));
        await expectLater(
          place.write(name, bytes),
          failsWith(PlaceProblem.strange),
        );
        await expectLater(place.delete(name), failsWith(PlaceProblem.strange));
      }
    },
  );

  test('knows a folder that is on this phone only', () async {
    expect(PhoneFolderPlace.isOnlyHere(await open('').leaveMark()), isFalse);
    folders.isCloud = false;
    expect(PhoneFolderPlace.isOnlyHere(await open('').leaveMark()), isTrue);
  });
}
