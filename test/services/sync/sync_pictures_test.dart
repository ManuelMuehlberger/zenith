import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/envelope.dart';
import 'package:zenith/services/sync/file_name.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/sync_engine.dart';
import 'package:zenith/services/sync/sync_pictures.dart';
import 'package:zenith/services/sync/sync_setup.dart';

import '../../helpers/pictures.dart';
import '../merge/merge_fixtures.dart';
import 'faulty_place.dart';
import 'sync_phones.dart';
import 'sync_world.dart';

void main() {
  final lab = PhoneLab();
  late SyncWorld world;
  late SyncedPhone a;
  late SyncedPhone b;
  const cover = 'cover_1.jpg';

  FaultyPlace place() => world.place;
  List<String> inPlace() => [
    for (final name in place().files.keys)
      if (PictureName.parse(name) != null) name,
  ];
  Future<SyncReport> sync(SyncedPhone phone) {
    world.time = world.time.add(const Duration(minutes: 1));
    return phone.sync();
  }

  /// Phone a has a workout with a picture, phone b has nothing.
  Future<void> begin({String name = cover}) async {
    a = await world.phoneWith(
      'a',
      Data()
        ..exercise('custom-a', 'Sled')
        ..workout('w', cover: name),
    );
    b = await world.phone('b');
    await a.begin();
  }

  setUp(() async {
    await lab.setUp();
    world = SyncWorld(lab, 1);
  });
  tearDown(lab.tearDown);

  test('a picture goes to the other phone, after the training', () async {
    await begin();
    a.keep(cover, [1, 2, 3]);
    final report = await sync(a);
    expect(report.pictures, noPictures);
    expect(inPlace(), hasLength(1));
    // The state is safe before the first picture is sent.
    expect(
      [for (final call in place().calls) call.split('.').first],
      ['list', 'write state', 'read state', 'write picture', 'read picture'],
    );
    var told = 0;
    b.onShown = () async => told++;
    final there = await sync(b);
    expect((there.outcome, there.pictures.arrived), (SyncOutcome.done, 1));
    expect(told, 2, reason: 'for the rows, and for the picture');
    expect(b.picturesNow, {
      cover: [1, 2, 3],
    });
    place().calls.clear();
    await sync(a);
    expect((await sync(b)).pictures, noPictures);
    await sync(a);
    expect(place().calls.where((call) => call.contains('picture')), isEmpty);
  });

  test('one that has not arrived yet stops nothing and comes later', () async {
    await begin();
    await sync(a);
    final early = await sync(b);
    expect(early.outcome, SyncOutcome.done);
    expect(early.pictures.missing, 1);
    a.keep(cover, [1, 2, 3]);
    expect((await sync(a)).pictures.missing, 0);
    expect((await sync(b)).pictures.arrived, 1);
    expect(b.picturesNow[cover], [1, 2, 3]);
  });

  test('a damaged one is not kept, and its phone sends it again', () async {
    await begin();
    a.keep(cover, [1, 2, 3]);
    await sync(a);
    final name = inPlace().single;
    place().files[name] = Uint8List.sublistView(place().files[name]!, 0, 99);
    final report = await sync(b);
    expect((report.outcome, report.pictures.missing), (SyncOutcome.done, 1));
    // Only what a person trained counts as damage of the data.
    expect(report.damaged, 0);
    expect(b.picturesNow, isEmpty);
    // It is not for this phone to delete it.
    expect(inPlace(), [name]);
    await sync(a);
    expect((await sync(b)).pictures.arrived, 1);
    expect(b.picturesNow[cover], [1, 2, 3]);
  });

  test('a run without a network for pictures is still done', () async {
    await begin();
    a.keep(cover, [1, 2, 3]);
    var writes = 0;
    place().faultOf = (kind) =>
        kind == 'write' && writes++ > 0 ? Fault.full : null;
    final report = await sync(a);
    expect(report.outcome, SyncOutcome.done);
    expect(report.pictures.problem, PlaceProblem.full);
    place().faultOf = null;
    expect((await sync(a)).pictures, noPictures);
    expect(inPlace(), hasLength(1));
  });

  test('a huge one is neither sent nor fetched', () async {
    await begin();
    final huge = Uint8List(SyncPictures.mostBytes + 1);
    a.keep(cover, huge);
    expect((await sync(a)).pictures.tooLarge, 1);
    expect(inPlace(), isEmpty);
    final name = PictureName.of(
      book: SyncWorld.book,
      picture: PictureName.keyOf(cover, book: SyncWorld.book),
      random: 'r' * 16,
    ).text;
    place().files[name] = Uint8List(huge.length + 100000);
    place().calls.clear();
    expect((await sync(b)).pictures.missing, 1);
    expect(place().calls, isNot(contains('read $name')));
    place().saysSizes = false;
    expect((await sync(b)).pictures.missing, 1);
    expect(b.picturesNow, isEmpty);
  });

  test('that of a deleted workout is not fetched, and stays here', () async {
    await begin();
    a.keep(cover, [1, 2, 3]);
    await sync(a);
    await a.phone.db.delete('Workout');
    await sync(a);
    place().calls.clear();
    expect((await sync(b)).pictures, noPictures);
    expect(place().calls.where((call) => call.contains('picture')), isEmpty);
    expect(b.picturesNow, isEmpty);
    expect(a.picturesNow, contains(cover));
    expect(inPlace(), hasLength(1));
  });

  test('that of a workout deleted elsewhere stays on this phone', () async {
    await begin();
    a.keep(cover, [1, 2, 3]);
    await sync(a);
    await sync(b);
    await a.phone.db.delete('Workout');
    await sync(a);
    expect((await sync(b)).gone, isNotEmpty);
    expect(b.picturesNow, contains(cover));
  });

  test('a picture that is there is never written over', () async {
    await begin();
    a.keep(cover, [1, 2, 3]);
    b.keep(cover, [9]);
    await sync(a);
    expect((await sync(b)).pictures, noPictures);
    expect(b.picturesNow[cover], [9]);
    // Two of one name cannot be told apart. The first one stays in the place.
    expect(inPlace(), hasLength(1));
  });

  test('an empty file is what a full disk left, and is replaced', () async {
    await begin();
    a.keep(cover, [1, 2, 3]);
    b.keep(cover, []);
    await sync(a);
    expect((await sync(b)).pictures.arrived, 1);
    expect(b.picturesNow[cover], [1, 2, 3]);
  });

  test('names that lead out of the folder are not followed', () async {
    for (final name in ['../out.jpg', '/etc/hosts', r'..\x', '..', '', 'a\n']) {
      expect(SyncPictures.isName(name), isFalse, reason: name);
    }
    expect(SyncPictures.isName(cover), isTrue);
    await begin(name: '../out.jpg');
    File('${a.documents.path}/out.jpg').writeAsBytesSync([1]);
    await sync(a);
    expect(inPlace(), isEmpty);
    expect((await sync(b)).pictures, noPictures);
    expect(File('${b.documents.path}/out.jpg').existsSync(), isFalse);
  });

  test(
    'a picture that an earlier version kept elsewhere comes along',
    () async {
      await begin();
      a.keep(cover, [1]);
      final old = File('${a.documents.path}/image_picker_1.JPG')
        ..writeAsBytesSync([4, 5, 6]);
      for (final image in [
        old.path,
        '["${old.path}"]',
        'file://${old.path}',
        'image_picker_1.JPG',
      ]) {
        await a.phone.db.update('Exercise', {
          'image': image,
        }, where: 'isCustom = 1');
        await sync(a);
        final row = await a.phone.db.query('Exercise', where: 'isCustom = 1');
        final name = row.single['image']! as String;
        expect(name, matches(RegExp(r'^[0-9a-f-]{36}\.jpg$')));
        expect(a.picturesNow[name], [4, 5, 6]);
        expect(old.existsSync(), isTrue);
        await sync(b);
        expect(b.picturesNow[name], [4, 5, 6]);
      }
      expect(b.picturesNow, hasLength(2), reason: 'the same name each time');
      // One that is gone keeps its row as it is.
      await a.phone.db.update('Exercise', {
        'image': '/gone.jpg',
      }, where: 'isCustom = 1');
      await sync(a);
      final row = await a.phone.db.query('Exercise', where: 'isCustom = 1');
      expect(row.single['image'], '/gone.jpg');
    },
  );

  test('where a picture was taken stays on the phone', () async {
    await begin();
    final picture = jpegWithPlace();
    expect(tellsThePlace(picture), isTrue);
    a.keep(cover, picture);
    await sync(a);
    final name = inPlace().single;
    final sent = SyncPictures.decode(name, place().files[name]!);
    expect(tellsThePlace(sent), isFalse);
  });

  test('two phones with the same picture send it once', () async {
    final data = Data()..workout('w', cover: cover);
    a = await world.phoneWith('a', data);
    a.keep(cover, [1, 2, 3]);
    await a.begin();
    await sync(a);
    b = await world.phoneWith('b', data);
    b.keep(cover, [1, 2, 3]);
    expect((await b.join()).outcome, JoinOutcome.done);
    place().calls.clear();
    await sync(b);
    // It is read once, to be sure that it is whole.
    final picture = inPlace().single;
    expect(place().calls.where((call) => call.contains('picture')), [
      'read $picture',
    ]);
    place().calls.clear();
    await sync(b);
    expect(place().calls, ['list']);
  });

  test('with a password nobody sees which picture it is', () async {
    await world.protect('correct horse');
    await begin();
    a.keep(cover, List.filled(100, 7));
    await sync(a);
    final name = PictureName.parse(inPlace().single)!;
    expect(name.picture, isNot(PictureName.keyOf(cover, book: SyncWorld.book)));
    final bytes = place().files[name.text]!;
    expect(String.fromCharCodes(bytes), isNot(contains(cover)));
    expect(String.fromCharCodes(bytes), contains('"lock":{'));
    expect(
      () => SyncPictures.decode(name.text, bytes),
      throwsA(isA<BadFile>()),
    );
    await sync(b);
    expect(b.picturesNow[cover], List.filled(100, 7));
  });

  test('a file under the name of another picture is refused', () async {
    await world.protect('correct horse');
    await begin();
    a.keep(cover, [1]);
    await sync(a);
    final name = inPlace().single;
    final other = PictureName.of(
      book: SyncWorld.book,
      picture: 'f' * 32,
      random: 'r' * 16,
    ).text;
    expect(
      () => SyncPictures.decode(other, place().files[name]!, seal: world.seal),
      throwsA(isA<BadFile>()),
    );
  });

  test('the app is closed at any step: whole pictures, no rest', () async {
    await begin();
    a.keep(cover, [1, 2, 3]);
    var steps = 0;
    var isDone = false;
    for (var at = 0; !isDone; at++) {
      place().files.clear();
      steps = 0;
      a.onStep = ({required isInTransaction}) async {
        if (steps++ == at) throw Killed();
      };
      try {
        await sync(a);
        isDone = true;
      } on Killed {
        a.restart();
      }
      a.onStep = null;
      expect((await sync(a)).pictures, noPictures);
      final name = inPlace().single;
      expect(SyncPictures.decode(name, place().files[name]!), [
        1,
        2,
        3,
      ], reason: 'step $at');
      for (final file in b.picturesNow.keys) {
        File('${b.pictures.path}/$file').deleteSync();
      }
      expect((await sync(b)).pictures.arrived, 1);
    }
    expect(steps, greaterThan(8));
  });
}
