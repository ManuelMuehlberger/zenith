import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/auto_backup.dart';
import '../../domain/auto_backup_wording.dart';
import '../../domain/stores.dart';
import '../../ui/icons.dart';
import 'auto_backup_choice.dart';
import 'auto_backup_form.dart';
import 'auto_backup_sheets.dart';
import 'backup_actions.dart';
import 'profile_note.dart';

/// Goes from the choice of a place to an automatic backup that is on, one sheet
/// after the other. Nothing is changed before the last one. [isAgain] first tries
/// the login that is still known, and with [phoneCounts] all phones get what this
/// one has. With [only] there is no choice between the places.
Future<void> setUpAutoBackup(
  AppStores stores,
  NavigatorState navigator, {
  bool isAgain = false,
  bool phoneCounts = false,
  BackupPlace? only,
}) => oneAtATime(
  stores.backup,
  () => _SetUp(
    stores,
    navigator,
    phoneCounts: phoneCounts,
    only: only,
  )._run(isAgain),
);

class _SetUp {
  _SetUp(
    this._stores,
    this._navigator, {
    required this.phoneCounts,
    required this.only,
  }) : _backup = _stores.autoBackup!,
       _steps = _stores.autoBackup!.setUp();

  final AppStores _stores;
  final NavigatorState _navigator;
  final AutoBackupStore _backup;
  final AutoBackupSetup _steps;
  final bool phoneCounts;
  final BackupPlace? only;

  /// What was chosen last.
  late BackupPlace _place = _backup.place ?? BackupPlace.server;

  /// Null once the app has gone on without this page.
  BuildContext? get _context => _navigator.mounted && _navigator.context.mounted
      ? _navigator.context
      : null;

  bool get _isOn => _backup.state == AutoBackupState.on;

  Future<void> _run(bool isAgain) async {
    final reached = await _reach(isAgain);
    if (reached == null) return;
    final data = reached.data;
    if (data.isEmpty) {
      if (!await _mayBeEmpty()) return;
      return _isOn ? _keep() : _begin();
    }
    final chosen = await _choose(data);
    if (chosen == null) return;
    if (_isOn && !chosen.isKnown) {
      return _say((
        title: 'There is other data ${inPlace(_place)}',
        text:
            'Nothing was changed. To join it, turn the automatic backup off '
            'first.',
      ));
    }
    if (chosen.needsPassword && !await _unlock(chosen)) return;
    if (_isOn) return _keep();
    if (chosen.isKnown) {
      return _finish('Saving your data', () => _steps.goOn(chosen));
    }
    return _join(chosen);
  }

  Future<ServerReached?> _reach(bool isAgain) async {
    AutoBackupIssue? issue;
    if (isAgain) {
      final context = _context;
      if (context == null) return null;
      final answer = await showProgressSheet<ServerAnswer>(
        context,
        title: 'Looking ${inPlace(_place)}',
        text: 'Nothing is changed yet.',
        work: _steps.connectAgain,
      );
      switch (answer) {
        case ServerReached():
          return answer;
        case ServerFailed(issue: final why):
          issue = why;
        case _:
      }
    }
    final places = [?only ?? (isAgain ? _backup.place : null)];
    if (places.isEmpty) places.addAll(_steps.places);
    var context = _context;
    if (!(places.length == 1 && places.single == BackupPlace.server)) {
      if (context == null || !context.mounted) return null;
      final chosen = await showPlaceSheet(
        context,
        _steps,
        places,
        issue: issue == null ? null : (place: _place, issue: issue),
      );
      if (chosen == null) return null;
      _place = chosen.place;
      if (chosen.reached case final reached?) return reached;
      // It was about another place.
      issue = null;
    }
    _place = BackupPlace.server;
    context = _context;
    if (context == null || !context.mounted) return null;
    return showServerSheet(context, _steps, issue: issue);
  }

  /// Whether it is fine that nobody has saved in the chosen place yet.
  Future<bool> _mayBeEmpty() async {
    final text = emptyText(_place, isMove: _isOn);
    if (text == null) return true;
    final context = _context;
    return context != null &&
        (await showEmptySheet(context, text: text, isMove: _isOn) ?? false);
  }

  Future<FoundData?> _choose(List<FoundData> data) async {
    final known = data.where((one) => one.isKnown).firstOrNull;
    if (known != null) return known;
    final context = _context;
    if (data.length == 1 || context == null) return data.firstOrNull;
    return showFoundSheet(context, data, _stores.now());
  }

  Future<bool> _unlock(FoundData data) async {
    final context = _context;
    return context != null &&
        (await showUnlockSheet(context, _steps, data, place: _place) ?? false);
  }

  Future<void> _keep() => _finish('Saving your data', _steps.keep);

  /// Nobody has saved there yet.
  Future<void> _begin() async {
    var context = _context;
    if (context == null) return;
    final protects = await showProtectSheet(context);
    if (protects == null) return;
    if (protects) {
      context = _context;
      if (context == null || !context.mounted) return;
      final recovery = await showNewPasswordSheet(context, _steps);
      context = _context;
      if (recovery == null || context == null || !context.mounted) return;
      if (await showRecoverySheet(context, recovery) != true) return;
    }
    return _finish('Saving your data', _steps.begin);
  }

  Future<void> _finish(String title, Future<JoinEnd> Function() last) async {
    final context = _context;
    if (context == null) return;
    final end = await showProgressSheet<JoinEnd>(
      context,
      title: title,
      text: 'The first time can take a while.',
      work: last,
    );
    await _end(end);
  }

  Future<void> _join(FoundData data) async {
    final context = _context;
    if (context == null) return;
    final looked = await showProgressSheet(
      context,
      title: 'Comparing your data',
      text: 'Nothing is changed yet.',
      work: () => _steps.preview(data),
    );
    if (looked == null) return;
    var preview = looked.preview;
    if (preview == null) return _end(looked.end);
    var isNew = false;
    while (true) {
      final context = _context;
      if (context == null || !context.mounted) return;
      var end = await showJoinSheet(
        context,
        preview!,
        place: _place,
        phoneCounts: phoneCounts,
        isNew: isNew,
        join: () => _steps.join(phoneCounts: phoneCounts),
      );
      if (end == JoinEnd.asks) end = await _ask();
      if (end != JoinEnd.changed) return _end(end);
      preview = _steps.changed;
      isNew = true;
    }
  }

  Future<JoinEnd?> _ask() async {
    final context = _context;
    if (context == null) return null;
    return showDeletedSheet(
      context,
      _steps.question!,
      place: _place,
      answer: ({required deletes}) =>
          _steps.join(phoneCounts: phoneCounts, deletes: deletes),
    );
  }

  Future<void> _end(JoinEnd? end) async {
    if (end == JoinEnd.done) {
      return noteOn(_navigator, 'Automatic backup is on', icon: ZIcon.check);
    }
    if (end == null) return;
    if (endText(end, _steps.issue, _place) case final why?) await _say(why);
  }

  Future<void> _say(({String title, String text}) why) async {
    final context = _context;
    if (context == null) return;
    await showMessageSheet(context, title: why.title, text: why.text);
  }
}
