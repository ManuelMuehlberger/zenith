import 'dart:convert';
import 'dart:io';

import 'package:zenith/dev/folder_place.dart';
import 'package:zenith/services/secret_store.dart';
import 'package:zenith/services/sync/phone_folders.dart';
import 'package:zenith/services/sync/phone_google.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/sync_worker.dart';
import 'package:zenith/services/sync/worker_engine.dart';

import 'sync_world.dart';

/// What a [SyncedPhone] has to give out, as a store of texts.
class PhoneSecrets implements SecretStore {
  PhoneSecrets(this._phone);
  final SyncedPhone _phone;

  @override
  Future<String?> read(String name) async {
    if (_phone.isShut) throw const SecretsUnavailable();
    return switch (name) {
      'writer' => _phone.identity.writer,
      'bookKey' when _phone.hasKey && _phone.world.seal != null =>
        '${SyncWorld.book} ${base64Encode(_phone.world.key)}',
      _ => null,
    };
  }

  @override
  Future<void> write(String name, String? value) async {
    if (name == 'writer') _phone.identity.writer = value;
  }

  @override
  Future<void> clear() async => _phone.identity.writer = null;
}

SyncWorker workerOf(
  SyncedPhone phone, {
  bool isApart = true,
  PhoneFolders folders = const PhoneFoldersService(),
  PhoneGoogle google = const PhoneGoogleService(),
}) => SyncWorker(
  () async => WorkerNeeds(
    database: () async => phone.phone.db,
    secrets: PhoneSecrets(phone),
    moment: () => (isWorkoutRunning: phone.isRunning, mayShow: phone.mayShow),
    now: () => phone.now,
    phone: phone.phone.name,
    app: phone.app,
    documents: phone.documents.path,
    onShown: () async => await phone.onShown?.call(),
    folders: folders,
    google: google,
  ),
  isApart: isApart,
);

/// A place that a worker can make for itself.
PlaceMaker folderPlace(Directory folder) => _placeIn(folder.path);

PlaceMaker _placeIn(String path) =>
    (_) => FolderPlace(path);

/// One where every call fails.
PlaceMaker brokenPlace(PlaceProblem problem) =>
    (_) => _Broken(problem);

class _Broken implements Place {
  _Broken(this.problem);
  final PlaceProblem problem;
  @override
  dynamic noSuchMethod(Invocation invocation) => throw PlaceError(problem);
}
