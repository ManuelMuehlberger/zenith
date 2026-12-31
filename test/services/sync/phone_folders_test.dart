import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/phone_folders.dart';
import 'package:zenith/services/sync/place.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel(PhoneFoldersService.channelName);
  const folders = PhoneFoldersService();
  final calls = <Object?>[];
  Object? answer;
  setUp(() {
    calls.clear();
    answer = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add([call.method, call.arguments]);
      if (answer case final Exception error) throw error;
      return answer;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Matcher failsWith(PlaceProblem problem) =>
      throwsA(isA<PlaceError>().having((it) => it.problem, 'problem', problem));

  test('hands names and paths to the phone', () async {
    expect(await folders.pick(), isNull);
    answer = {'name': 'Backups', 'bookmark': 'b'};
    expect(await folders.pick(), (name: 'Backups', bookmark: 'b'));
    answer = null;
    await folders.read('b', 'a.zen', '/tmp/a');
    await folders.write('b', 'a.zen', '/tmp/a');
    await folders.delete('b', 'a.zen');
    expect(calls.skip(2), [
      [
        'read',
        {'bookmark': 'b', 'name': 'a.zen', 'path': '/tmp/a'},
      ],
      [
        'write',
        {'bookmark': 'b', 'name': 'a.zen', 'path': '/tmp/a'},
      ],
      [
        'delete',
        {'bookmark': 'b', 'name': 'a.zen'},
      ],
    ]);
  });

  test('takes what the phone lists', () async {
    answer = {
      'files': {'a.zen': 3, 'b.zen': null},
      'isCloud': true,
      'renewed': 'c',
    };
    final listing = await folders.list('b');
    expect(listing.files, [
      (name: 'a.zen', size: 3),
      (name: 'b.zen', size: null),
    ]);
    expect((listing.isCloud, listing.renewed), (true, 'c'));

    // No answer is not an empty folder.
    for (final other in [null, 'a', <String, Object?>{}]) {
      answer = other;
      await expectLater(folders.list('b'), failsWith(PlaceProblem.strange));
    }
    answer = 'a';
    await expectLater(folders.pick(), failsWith(PlaceProblem.strange));
  });

  test('a problem comes without a text of the phone', () async {
    for (final problem in PlaceProblem.values) {
      answer = PlatformException(code: problem.name, message: '/private/a');
      await expectLater(folders.list('b'), failsWith(problem));
    }
    answer = PlatformException(code: 'other');
    await expectLater(folders.list('b'), failsWith(PlaceProblem.strange));
    messenger.setMockMethodCallHandler(channel, null);
    await expectLater(folders.list('b'), failsWith(PlaceProblem.unsupported));
  });
}
