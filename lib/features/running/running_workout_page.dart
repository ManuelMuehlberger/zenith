import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/minimise_drag.dart';
import '../../domain/session.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/surfaces.dart';
import 'finish_sheets.dart';
import 'keep_awake.dart';
import 'running_controller.dart';
import 'running_header.dart';
import 'workout_list.dart';

/// Room to scroll an exercise above the thumb.
const _end = 120.0;

/// The running workout: every exercise on a line, one of them open.
class RunningWorkoutPage extends StatefulWidget {
  const RunningWorkoutPage({super.key});

  @override
  State<RunningWorkoutPage> createState() => _RunningWorkoutPageState();
}

class _RunningWorkoutPageState extends State<RunningWorkoutPage> {
  RunningController? _controller;
  late final _scroll = MinimiseScrollController(() => MinimiseDrag.of(context));
  final _rows = <String, GlobalKey>{};

  /// The page showed a workout. Once that is finished or discarded, the page
  /// is empty while it is left.
  var _hadWorkout = false;

  /// The open exercise the list was last scrolled for.
  String? _shown;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stores = AppScope.of(context);
    if (_controller?.stores == stores) return;
    _release();
    final controller = RunningController(stores: stores, onError: _say);
    _controller = controller;
    stores.session.addListener(_follow);
    _shown = controller.workout?.currentExerciseId;
    _scrollAfterFrame(animate: false);
  }

  void _say(String failure) {
    if (mounted) showZNote(context, failure);
  }

  /// When another exercise opens, the one before it stays visible above.
  void _follow() {
    final current = _controller?.workout?.currentExerciseId;
    if (current == _shown) return;
    _shown = current;
    _scrollAfterFrame(animate: true);
  }

  void _scrollAfterFrame({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ids = [
        for (final e
            in _controller?.workout?.exercises ?? const <SessionExercise>[])
          e.id,
      ];
      final current = ids.indexOf(_shown ?? '');
      if (current < 0) return;
      final row = _rows[ids[current == 0 ? 0 : current - 1]]?.currentContext;
      if (row == null) return;
      unawaited(
        Scrollable.ensureVisible(
          row,
          duration: animate && !ZMotion.calm(context)
              ? ZMotion.card
              : Duration.zero,
          curve: ZMotion.settle,
        ),
      );
    });
  }

  void _release() {
    final controller = _controller;
    if (controller == null) return;
    controller.session.removeListener(_follow);
    controller.dispose();
  }

  @override
  void dispose() {
    _release();
    _scroll.dispose();
    super.dispose();
  }

  Widget _centred(Widget child) => Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: ZSize.maxContentWidth),
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    final stores = controller.stores;
    return ListenableBuilder(
      listenable: Listenable.merge([
        controller,
        controller.session,
        stores.profile,
      ]),
      builder: (context, _) {
        final workout = controller.workout;
        if (workout == null) {
          if (_hadWorkout) return ColoredBox(color: context.z.page);
          return const ZPage(
            header: ZHeader(),
            children: [Center(child: Text('No workout is running'))],
          );
        }
        _hadWorkout = true;
        return KeepAwake(
          child: Scaffold(
            backgroundColor: context.z.page,
            body: SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _centred(
                    RunningHeader(
                      workout: workout,
                      now: stores.now,
                      onFinish: () => askToFinish(context, controller),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _scroll,
                      // A short workout can be pulled down by its list too.
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.only(
                        bottom: _end + MediaQuery.paddingOf(context).bottom,
                      ),
                      child: _centred(
                        WorkoutList(
                          controller: controller,
                          rowKey: (id) => _rows.putIfAbsent(id, GlobalKey.new),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
