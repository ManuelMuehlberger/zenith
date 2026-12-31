import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/domain/auto_backup_wording.dart';
import 'package:zenith/domain/backup_contents.dart';

final _now = DateTime(2026, 12, 22, 18, 32);

void main() {
  test('when it was saved', () {
    expect(savedText(null, _now), 'Nothing saved yet');
    expect(savedText(_now, _now), 'Saved today at 18:32');
    expect(
      savedText(DateTime(2026, 12, 21, 7, 5), _now),
      'Saved yesterday at 07:05',
    );
    expect(savedText(DateTime(2026, 12, 3), _now), 'Saved on 3 December');
    expect(savedText(DateTime(2025, 12, 3), _now), 'Saved on 3 December 2025');
  });

  test('the row in Profile says the most important', () {
    final backup = SampleStores(now: () => _now).sampleAutoBackup;
    String? text() => autoBackupRowText(backup, _now);
    expect(text(), isNull);
    backup.turnOn();
    expect(text(), 'Saved today at 18:32');
    backup.hasUnsaved = true;
    expect(text(), 'Not all saved yet');
    backup.issue = AutoBackupIssue.offline;
    expect(text(), 'Not all saved yet');
    backup.issue = AutoBackupIssue.refused;
    expect(text(), 'Wrong name or password');
    backup.question = const MuchDeleted(isHere: true, workouts: 12);
    expect(text(), 'Has a question');
    backup.state = AutoBackupState.replaced;
    expect(text(), 'Stopped, as a backup was restored');
  });

  test('what was deleted', () {
    expect(
      deletedTitle(const MuchDeleted(isHere: true, workouts: 12)),
      '12 workouts were deleted',
    );
    expect(
      deletedTitle(
        const MuchDeleted(
          isHere: true,
          workouts: 1,
          plans: 3,
          bodyWeights: 2,
          ownExercises: 6,
        ),
      ),
      '1 workout, 3 workouts to start, 2 body weights and 6 own exercises '
      'were deleted',
    );
    expect(
      deletedTitle(const MuchDeleted(isHere: true, bodyWeights: 1)),
      '1 body weight was deleted',
    );
    expect(deletedTitle(const MuchDeleted(isHere: false)), 'A lot was deleted');
    expect(
      deletedText(const MuchDeleted(isHere: true)),
      startsWith('On this phone'),
    );
    expect(
      deletedText(const MuchDeleted(isHere: false)),
      startsWith('On another phone'),
    );
  });

  test('data on a server', () {
    expect(
      foundText((
        id: 'a',
        phones: 1,
        savedAt: _now,
        needsPassword: false,
        isKnown: false,
      ), _now),
      '1 phone, last saved today at 18:32',
    );
  });

  test('joining says what comes, goes and differs', () {
    const preview = JoinPreview(
      contents: BackupContents(
        onlyInBackup: 12,
        onlyOnPhone: 214,
        bodyWeights: 1,
        plans: ['Push', 'Pull'],
        ownExercises: 3,
      ),
      differs: DataDifferences(
        workouts: 2,
        bodyWeights: 1,
        plans: ['Push day'],
        exercises: ['Sled', 'Rope'],
        folders: ['Gym'],
        hasOtherSettings: true,
      ),
    );
    expect(
      joinTitle(preview, phoneCounts: false),
      '214 workouts come to this phone',
    );
    expect(joinNotes(preview, phoneCounts: false), [
      'From this phone 12 workouts, 2 workouts to start, 1 body weight and '
          '3 own exercises go to the server.',
      'Not the same on both: 2 workouts, 1 body weight, the workout to start '
          'Push day, 2 of your own exercises, the folder Gym and your '
          'settings. The server counts there.',
      'What was deleted on only one side comes back.',
      'What this phone has now is kept, so you can go back.',
      'The data has no password. Whoever can open the folder can read it.',
    ]);
    expect(joinTitle(preview, phoneCounts: true), 'Use the backup everywhere?');
    expect(joinNotes(preview, phoneCounts: true), [
      'The server and all your phones get what this phone has now.',
      '214 workouts are only on the server. They are deleted.',
      'What this phone has now is kept, so you can go back.',
      'The data has no password. Whoever can open the folder can read it.',
    ]);
  });

  test('joining with one or nothing', () {
    JoinPreview having({int comes = 0, int goes = 0, bool isEmpty = false}) =>
        JoinPreview(
          contents: BackupContents(
            onlyInBackup: goes,
            onlyOnPhone: comes,
            isPhoneEmpty: isEmpty,
          ),
          hasPassword: true,
          damaged: isEmpty ? 1 : 0,
        );
    expect(joinTitle(having(), phoneCounts: false), 'Put both together?');
    expect(
      joinTitle(having(comes: 1), phoneCounts: false),
      '1 workout comes to this phone',
    );
    expect(
      joinNotes(having(goes: 1), phoneCounts: false).first,
      'From this phone 1 workout goes to the server.',
    );
    expect(
      joinNotes(having(comes: 1), phoneCounts: true)[1],
      '1 workout is only on the server. It is deleted.',
    );
    expect(joinNotes(having(isEmpty: true), phoneCounts: false), [
      "1 file on the server can't be read. Something may be missing.",
    ]);
  });

  test('every problem and every end has words', () {
    for (final issue in AutoBackupIssue.values) {
      expect(issueTitle(issue), isNotEmpty);
      expect(issueText(issue), endsWith('.'));
    }
    for (final end in JoinEnd.values) {
      final isSaid = !{
        JoinEnd.done,
        JoinEnd.asks,
        JoinEnd.changed,
      }.contains(end);
      expect(endText(end, null) != null, isSaid, reason: end.name);
    }
    expect(
      endText(JoinEnd.server, AutoBackupIssue.full)!.title,
      'The server is full',
    );
    for (final end in UnlockEnd.values) {
      expect(unlockText(end, null).isEmpty, end == UnlockEnd.open);
    }
    expect(
      unlockText(UnlockEnd.server, AutoBackupIssue.gone),
      'The folder on the server is gone.',
    );
  });

  test('an earlier day', () {
    SavedDay day(String? phone, {bool isBeforeJoin = false}) => (
      id: 'a',
      savedAt: DateTime(2026, 12, 19, 9, 5),
      phone: phone,
      isBeforeJoin: isBeforeJoin,
    );
    expect(earlierDayTitle(day('iPhone'), _now), 'Sat 19 Dec at 09:05');
    expect(earlierDayText(day('iPhone')), 'iPhone');
    expect(earlierDayText(day(null)), isNull);
    expect(
      earlierDayText(day('iPhone', isBeforeJoin: true)),
      'iPhone, before it joined',
    );
    expect(
      earlierDayText(day(null, isBeforeJoin: true)),
      'Before a phone joined',
    );
  });
}
