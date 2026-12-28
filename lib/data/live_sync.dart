import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../domain/cover.dart';
import '../domain/live_card.dart';
import '../services/live_activity_service.dart';
import 'serial_queue.dart';

/// Draws a cover as a PNG for the live card.
// policy: allow-public-api the app hands in how covers are drawn.
typedef DrawCover = Future<Uint8List?> Function(CoverSpec cover);

/// Keeps the live card like the running workout, and brings the taps on it to
/// the store, each one once.
///
/// The phone writes every tap to a file before it shows anything. The store
/// applies it and remembers its number. Only then the next card, which names
/// that number, lets the phone drop the tap. Whenever the app ends in between,
/// the tap comes again, and applying it again changes nothing.
// policy: allow-public-api used by the session store.
class LiveSync {
  LiveSync({
    required this.live,
    required this.read,
    required this.apply,
    this.drawCover,
  });
  final LiveActivity live;

  /// The card to show now, null without a workout.
  final ({
    LiveCard card,
    CoverSpec cover,
    bool vibrate,
    bool sound,
    int applied,
  })?
  Function()
  read;

  /// Stores one tap. One that throws an exception stays with the phone.
  final Future<void> Function(LiveTap tap) apply;
  final DrawCover? drawCover;

  final _logger = Logger('LiveSync');
  final _changes = SerialQueue();
  Future<void>? _showing;
  var _dirty = false;
  String? _shown;
  String? _cover;
  Timer? _soon;
  var _disposed = false;

  /// Applies everything that was tapped so far. Throws if a tap cannot be
  /// stored now. It stays with the phone then, and so do those after it, which
  /// build on it.
  Future<void> catchUp() => _changes.run(() async {
    for (final json in await live.taps()) {
      final tap = _read(json);
      if (tap == null) continue;
      try {
        await apply(tap);
      } on Error catch (error, stackTrace) {
        // A mistake in the code, not in the storage: it would fail each time,
        // and no workout could be finished anymore.
        _logger.severe('Passing over a tap: $json', error, stackTrace);
      }
    }
  });

  /// One that cannot be read must not hold back those after it.
  LiveTap? _read(String json) {
    try {
      return LiveTap.fromJson(jsonDecode(json) as Map<String, Object?>);
    } on Object catch (error, stackTrace) {
      _logger.severe('Ignoring an unreadable tap: $json', error, stackTrace);
      return null;
    }
  }

  /// Shows what [read] says, unless it is there already. Changes that come
  /// while one is sent are sent together afterwards.
  void refresh() {
    _soon?.cancel();
    _dirty = true;
    _showing ??= _show().whenComplete(() => _showing = null);
  }

  /// Like [refresh], for a value that is still being turned.
  void refreshSoon() {
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 400), refresh);
  }

  /// Sends the card again, for example because the system ended it.
  void refreshAlways() {
    _shown = null;
    refresh();
  }

  Future<void> _show() async {
    // What changed the store may change it again before it is done.
    await null;
    while (_dirty && !_disposed) {
      _dirty = false;
      try {
        await _send();
      } catch (error, stackTrace) {
        _shown = null;
        _logger.warning('Failed to show the live card', error, stackTrace);
      }
    }
  }

  Future<void> _send() async {
    final now = read();
    if (now == null) {
      if (_shown == '') return;
      _shown = '';
      // The phone throws the picture away with the card.
      _cover = null;
      return live.show(null);
    }
    final card = jsonEncode({
      ...now.card.toJson(),
      'applied': now.applied,
      'vibrate': now.vibrate,
      'sound': now.sound,
      'cover': await _coverOf(now.cover),
    });
    if (card == _shown) return;
    _shown = card;
    await live.show(card);
  }

  /// The name of the stored picture. It changes with the picture.
  Future<String?> _coverOf(CoverSpec spec) async {
    final key = [
      spec.style.name,
      spec.color.name,
      for (final e in spec.exercises)
        '${e.family.name}${e.sets}x${e.firstReps}',
      ?spec.image,
    ].join('-').replaceAll(RegExp('[^A-Za-z0-9-]'), '');
    final name = _hash(key);
    if (name == _cover) return name;
    try {
      final png = await drawCover?.call(spec);
      if (png == null) return null;
      await live.keepCover(name, png);
      return _cover = name;
    } catch (error, stackTrace) {
      _logger.warning('Failed to draw the cover', error, stackTrace);
      return null;
    }
  }

  /// FNV-1a: the same in every run of the app, unlike [Object.hashCode].
  static String _hash(String text) {
    var hash = 0x811c9dc5;
    for (final unit in text.codeUnits) {
      hash = (hash ^ unit) * 0x01000193 & 0xffffffff;
    }
    return hash.toRadixString(16);
  }

  /// Nothing is sent anymore. The card stays.
  void dispose() {
    _soon?.cancel();
    _disposed = true;
  }
}
