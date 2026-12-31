import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_auto_backup.dart';
import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/domain/stores.dart';

void main() {
  test('goes the way of a set-up without doing anything', () async {
    final backup = SampleAutoBackup(
      () => DateTime(2026, 12, 22, 18),
      openBackup: () async => (result: BackupResult.cancelled, backup: null),
    );
    var changes = 0;
    backup.addListener(() => changes++);
    backup.answered = const AddressIsOpen();
    final setUp = backup.setUp();
    expect(
      await setUp.connect(address: 'a', name: 'b', password: 'c'),
      isA<AddressIsOpen>(),
    );
    expect(
      await setUp.connect(
        address: 'a',
        name: 'b',
        password: 'c',
        isNearFine: true,
      ),
      isA<ServerReached>(),
    );
    backup.ends.add(JoinEnd.server);
    expect(await setUp.begin(), JoinEnd.server);
    expect(changes, 0);
    expect(await setUp.begin(), JoinEnd.done);
    expect(backup.state, AutoBackupState.on);
    expect(changes, 1);

    await backup.turnOff();
    expect(backup.remembers, isTrue);
    await backup.forget();
    expect(backup.remembers, isFalse);
  });

  test('a folder is kept only when one was picked', () async {
    final backup = SampleAutoBackup(
      () => DateTime(2026, 12, 22, 18),
      openBackup: () async => (result: BackupResult.cancelled, backup: null),
    )..isPicked = false;
    final setUp = backup.setUp();
    expect(await setUp.choose(BackupPlace.folder), isNull);

    backup.isPicked = true;
    expect(await setUp.choose(BackupPlace.folder), isA<ServerReached>());
    expect(backup.place, isNull);

    await setUp.begin();
    expect((backup.place, backup.placeName), (BackupPlace.folder, 'Backups'));
    expect(backup.setUp().before, isNull);

    await backup.turnOff();
    expect((backup.place, backup.placeName), (null, null));
  });
}
