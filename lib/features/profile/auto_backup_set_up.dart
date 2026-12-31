import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/auto_backup.dart';
import '../../domain/auto_backup_wording.dart';
import '../../domain/stores.dart';
import '../../ui/icons.dart';
import 'auto_backup_form.dart';
import 'auto_backup_sheets.dart';
import 'backup_actions.dart';
import 'profile_note.dart';

/// Goes from an address to an automatic backup that is on, one sheet after the
/// other. Nothing is changed before the last one. After a backup was restored,
/// [isAgain] uses the login that is still known, and with [phoneCounts] all
/// phones get what this one has.
Future<void> setUpAutoBackup(
  AppStores stores,
  NavigatorState navigator, {
  bool isAgain = false,
  bool phoneCounts = false,
}) => oneAtATime(
  stores.backup,
  () => _SetUp(stores, navigator, phoneCounts: phoneCounts)._run(isAgain),
);

class _SetUp {
  _SetUp(this._stores, this._navigator, {required this.phoneCounts})
    : _backup = _stores.autoBackup!,
      _steps = _stores.autoBackup!.setUp();

  final AppStores _stores;
  final NavigatorState _navigator;
  final AutoBackupStore _backup;
  final AutoBackupSetup _steps;
  final bool phoneCounts;

  /// Null once the app has gone on without this page.
  BuildContext? get _context => _navigator.mounted && _navigator.context.mounted
      ? _navigator.context
      : null;

  bool get _isOn => _backup.state == AutoBackupState.on;

  Future<void> _run(bool isAgain) async {
    final reached = await _reach(isAgain);
    if (reached == null) return;
    final data = reached.data;
    if (data.isEmpty) return _isOn ? _keep() : _begin();
    final chosen = await _choose(data);
    if (chosen == null) return;
    if (_isOn && !chosen.isKnown) {
      return _say((
        title: 'There is other data on this server',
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
        title: 'Looking at the server',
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
    final context = _context;
    if (context == null || !context.mounted) return null;
    return showServerSheet(context, _steps, issue: issue);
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
        (await showUnlockSheet(context, _steps, data) ?? false);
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
      answer: ({required deletes}) =>
          _steps.join(phoneCounts: phoneCounts, deletes: deletes),
    );
  }

  Future<void> _end(JoinEnd? end) async {
    if (end == JoinEnd.done) {
      return noteOn(_navigator, 'Automatic backup is on', icon: ZIcon.check);
    }
    if (end == null) return;
    if (endText(end, _steps.issue) case final why?) await _say(why);
  }

  Future<void> _say(({String title, String text}) why) async {
    final context = _context;
    if (context == null) return;
    await showMessageSheet(context, title: why.title, text: why.text);
  }
}
