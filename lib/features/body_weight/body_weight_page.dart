import 'dart:async';

import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_state.dart';
import '../../domain/stores.dart';
import '../../ui/navigation.dart';
import '../../ui/surfaces.dart';
import 'entry_card.dart';
import 'history_card.dart';
import 'weight_data.dart';

/// How the body weight went, and today's on a ruler.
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
    _app = app;
    _data = null;
    _sources = Listenable.merge([
      stores.insights,
      stores.profile,
      app.timeframe,
    ])..addListener(_forget);
    _awaitMidnight();
  }

  @override
  void dispose() {
    _midnight?.cancel();
    _lifecycle.dispose();
    _sources?.removeListener(_forget);
    _turned.dispose();
    super.dispose();
  }

  void _forget() => setState(() => _data = null);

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

  WeightData get _read =>
      _data ??= WeightData.read(_stores!, _app!.timeframe.value);

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    final kg = _turned.value ?? _read.startKg;
    try {
      await _stores!.profile.saveBodyWeight(kg);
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
      onSave: () => unawaited(_save()),
    );
    return ZPage(
      header: ZHeader(
        title: 'Body weight',
        trailing: ZTimeframeButton(
          value: data.frame,
          onChanged: (frame) => _app!.timeframe.value = frame,
        ),
      ),
      // The graph takes the room above the ruler. Without one the ruler stays at
      // the top.
      fills: data.entries.isNotEmpty,
      children: [
        if (data.entries.isNotEmpty) ...[
          HistoryCard(data: data),
          // A note stays above it, so that the button can be tapped again.
          ZNoteFloor(child: entry),
        ] else
          entry,
      ],
    );
  }
}
