import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_state.dart';
import '../../app/card_route.dart';
import '../../app/routes.dart';
import '../../domain/insights.dart';
import '../../domain/mood.dart';
import '../../domain/mood_changes.dart';
import '../../domain/mood_groups.dart';
import '../../domain/mood_wording.dart';
import '../../domain/stores.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/navigation.dart';
import '../../ui/surfaces.dart';
import 'mood_cards.dart';
import 'mood_hero.dart';
import 'mood_texts.dart';
import 'mood_view.dart';

/// Under this many rated workouts their list is shown right away.
const _listedBelow = 8;

/// How the mood changed over a timeframe.
class MoodPage extends StatefulWidget {
  const MoodPage({super.key});

  @override
  State<MoodPage> createState() => _MoodPageState();
}

class _MoodPageState extends State<MoodPage> {
  final _view = MoodView();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _view.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stores = AppScope.of(context);
    final timeframe = AppState.of(context).timeframe;
    return ListenableBuilder(
      listenable: Listenable.merge([_view, timeframe, stores.history]),
      builder: (context, _) => _page(context, stores, timeframe),
    );
  }

  Widget _page(
    BuildContext context,
    AppStores stores,
    ValueNotifier<Timeframe> timeframe,
  ) {
    final history = stores.history.workouts;
    final moods = moodEntries(history);
    final now = stores.now();
    final span = moodSpan(
      timeframe.value,
      moods,
      first: history.lastOrNull?.startedAt ?? now,
      today: now,
    );
    return ZPage(
      controller: _scroll,
      header: ZHeader(
        title: 'Mood',
        trailing: ZTimeframeButton(
          value: timeframe.value,
          onChanged: (frame) {
            _view.clear();
            timeframe.value = frame;
          },
        ),
      ),
      children: [
        MoodHero(moods: moods, span: span, view: _view),
        for (final card in _cards(context, moods, span)) BelowCard(child: card),
      ],
    );
  }

  List<Widget> _cards(
    BuildContext context,
    List<MoodEntry> moods,
    MoodSpan span,
  ) {
    final picked = _view.pick != null;
    final count = span.entries.length;
    final listed = picked || (count > 0 && count < _listedBelow);
    return [
      if (!picked) ..._patterns(context, moods, span),
      if (listed)
        MoodWorkoutsCard(
          today: span.today,
          onTap: (entry) =>
              unawaited(Routes.pastWorkout(context, entry.workoutId)),
          workouts: [
            for (final place in pickedMoods(moods, span, _view).reversed)
              moods[place],
          ],
        ),
    ];
  }

  List<Widget> _patterns(
    BuildContext context,
    List<MoodEntry> moods,
    MoodSpan span,
  ) {
    final changes = moodChanges(moods, span);
    final groups = moodGroups(moods, span);
    return [
      if (changes.isNotEmpty)
        MoodChangesCard(
          changes: changes,
          unit: span.unit,
          today: span.today,
          onTap: (change) => _show(context, change),
        ),
      for (final group in groups) MoodGroupCard(group),
      if (groups.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Text(
            moodFootnote,
            style: ZText.tiny.copyWith(color: context.z.inkSoft),
          ),
        ),
    ];
  }

  /// Lights a change up in the picture at the top of the page.
  void _show(BuildContext context, MoodChange change) {
    _view.choose(MoodPick.change(change));
    if (!_scroll.hasClients) return;
    if (ZMotion.calm(context)) return _scroll.jumpTo(0);
    unawaited(
      _scroll.animateTo(0, duration: ZMotion.fold, curve: ZMotion.settle),
    );
  }
}
