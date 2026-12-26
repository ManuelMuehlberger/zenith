import 'dart:async';

import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_state.dart';
import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/stores.dart';
import '../../domain/weight_points.dart';
import '../../ui/navigation.dart';
import '../../ui/surfaces.dart';
import 'day_sheet.dart';
import 'entry_card.dart';
import 'history_card.dart';
import 'weight_data.dart';

/// How the body weight went, and today's on a ruler at the bottom, where a thumb
/// reaches it.
class BodyWeightPage extends StatefulWidget {
  const BodyWeightPage({super.key});

  @override
  State<BodyWeightPage> createState() => _BodyWeightPageState();
}

class _BodyWeightPageState extends State<BodyWeightPage> {
  final _logger = Logger('BodyWeightPage');
  final _turned = ValueNotifier<double?>(null);
  late final AppLifecycleListener _lifecycle;
  AppStores? _stores;
  AppState? _app;
  Listenable? _sources;
  Timer? _midnight;
  var _saving = false;

  /// Whether the ruler is out although today has a weight.
  var _open = false;

  /// The days behind an average that were opened, the last one shown.
  final _zooms = <(DateTime, DateTime)>[];

  /// Null after a change, until the next build reads it again.
  WeightData? _data;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _newDay);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stores = AppScope.of(context);
    final app = AppState.of(context);
    if (stores == _stores && app == _app) return;
    _sources?.removeListener(_forget);
    _stores = stores;
    _data = null;
    _sources = Listenable.merge([stores.insights, stores.profile])
      ..addListener(_forget);
    _app?.timeframe.removeListener(_leaveDays);
    app.timeframe.addListener(_leaveDays);
    _app = app;
    _awaitMidnight();
  }

  @override
  void dispose() {
    _midnight?.cancel();
    _lifecycle.dispose();
    _sources?.removeListener(_forget);
    _app?.timeframe.removeListener(_leaveDays);
    _turned.dispose();
    super.dispose();
  }

  void _forget() => setState(() => _data = null);

  void _leaveDays() {
    _zooms.clear();
    _forget();
  }

  void _choose(Timeframe frame) {
    // The same one again also leaves the days of an average.
    _leaveDays();
    _app!.timeframe.value = frame;
  }

  void _change(WeightPoint day) {
    if (daysBetween(day.from, _read.today) == 0) {
      setState(() => _open = true);
      return;
    }
    showWeightDay(context, data: _read, day: day, store: _stores!.profile);
  }

  void _zoomInto(WeightPoint point) {
    _zooms.add(daysAround(point, _read.today));
    _forget();
  }

  void _zoomOut() {
    _zooms.removeLast();
    _forget();
  }

  /// "Today" moves on without any store changing, while the page is open or
  /// while the app sleeps.
  void _newDay() {
    _forget();
    _awaitMidnight();
  }

  void _awaitMidnight() {
    _midnight?.cancel();
    final now = _stores!.now();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now), _newDay);
  }

  WeightData get _read => _data ??= WeightData.read(
    _stores!,
    _app!.timeframe.value,
    zoom: _zooms.lastOrNull,
  );

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    final kg = _turned.value ?? _read.startKg;
    try {
      await _stores!.profile.saveBodyWeight(kg);
      _turned.value = null;
      _open = false;
      if (mounted) _leaveDays();
    } catch (error, stackTrace) {
      _logger.severe("Couldn't save the body weight", error, stackTrace);
      // The ruler keeps the weight for another try.
      if (mounted) showZNote(context, "Couldn't save the body weight");
    }
    _saving = false;
  }

  @override
  Widget build(BuildContext context) {
    final data = _read;
    final entry = EntryCard(
      data: data,
      turned: _turned,
      open: _open,
      onOpen: () => setState(() => _open = true),
      onSave: () => unawaited(_save()),
    );
    return ZPage(
      header: ZHeader(
        title: 'Body weight',
        trailing: ZTimeframeButton(value: data.frame, onChanged: _choose),
      ),
      // The graph takes the room above the ruler. Without one the ruler stays at
      // the top.
      fills: data.entries.isNotEmpty,
      children: [
        if (data.entries.isNotEmpty) ...[
          HistoryCard(
            data: data,
            onChange: _change,
            onZoom: _zoomInto,
            onBack: _zooms.isEmpty ? null : _zoomOut,
          ),
          // A note stays above it, so that the button can be tapped again.
          ZNoteFloor(child: entry),
        ] else
          entry,
      ],
    );
  }
}
