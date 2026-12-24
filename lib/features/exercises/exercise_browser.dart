import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import 'browser_controller.dart';
import 'exercise_row.dart';
import 'filter_bar.dart';

/// add: several can be chosen. swap: a tap chooses one. library: a tap opens
/// the info.
enum BrowserMode { add, swap, library }

/// Search, filters and the list of all exercises. It has its own scrolling,
/// because hundreds of rows in one card have to be built lazily.
class ExerciseBrowser extends StatefulWidget {
  const ExerciseBrowser({required this.mode, super.key});
  final BrowserMode mode;

  @override
  State<ExerciseBrowser> createState() => _ExerciseBrowserState();
}

class _ExerciseBrowserState extends State<ExerciseBrowser> {
  BrowserController? _controller;
  final _search = TextEditingController();
  final _scroll = ScrollController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = AppScope.of(context).exercises;
    if (_controller?.store == store) return;
    _controller?.dispose();
    _controller = BrowserController(store);
  }

  @override
  void dispose() {
    _controller?.dispose();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  BrowserController get _list => _controller!;

  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _clear() {
    _search.clear();
    _list.clearFilters();
    _toTop();
  }

  void _open(String id) {
    switch (widget.mode) {
      case BrowserMode.add:
        _list.toggle(id);
      case BrowserMode.swap:
        Navigator.of(context).pop([id]);
      case BrowserMode.library:
        unawaited(Routes.exerciseInfo(context, id));
    }
  }

  /// A new exercise is taken right away where exercises are being chosen.
  Future<void> _create() async {
    final text = _list.text.trim();
    final id = await Routes.ownExercise(
      context,
      name: text.isEmpty ? '' : text[0].toUpperCase() + text.substring(1),
    );
    if (id == null || !mounted) return;
    _clear();
    if (widget.mode != BrowserMode.library) _open(id);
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
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.z.page,
    body: SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: _list,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _centred(
              ZHeader(
                title: switch (widget.mode) {
                  BrowserMode.add => 'Add exercises',
                  BrowserMode.swap => 'Swap exercise',
                  BrowserMode.library => 'Exercises',
                },
              ),
            ),
            _centred(
              FilterBar(controller: _list, search: _search, onChanged: _toTop),
            ),
            Expanded(child: _results(context)),
            if (_list.picked.isNotEmpty) _bottom(context),
          ],
        ),
      ),
    ),
  );

  Widget _results(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final side = math.max(
        ZSize.margin,
        (constraints.maxWidth - ZSize.maxContentWidth) / 2,
      );
      return CustomScrollView(
        controller: _scroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: side),
            sliver: DecoratedSliver(
              decoration: BoxDecoration(
                color: context.z.card,
                borderRadius: const BorderRadius.all(
                  Radius.circular(ZSize.cardCorner),
                ),
              ),
              sliver: SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                sliver: _list.hits.isEmpty
                    ? SliverToBoxAdapter(child: _nothing())
                    : _rows(),
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              side,
              ZSize.gap,
              side,
              16 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverToBoxAdapter(child: _createButton()),
          ),
        ],
      );
    },
  );

  Widget _rows() {
    final hits = _list.hits;
    final added = _list.picked.toSet();
    return SliverList.builder(
      itemCount: hits.length,
      itemBuilder: (context, index) {
        final exercise = hits[index];
        return ExerciseRow(
          key: ValueKey(exercise.id),
          exercise: exercise,
          added: widget.mode == BrowserMode.add
              ? added.contains(exercise.id)
              : null,
          onInfo: widget.mode == BrowserMode.library
              ? null
              : () => unawaited(Routes.exerciseInfo(context, exercise.id)),
          onTap: () => _open(exercise.id),
        );
      },
    );
  }

  Widget _nothing() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
    child: SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 12,
        children: [
          const Text('No exercises found', style: ZText.body),
          ZSmallButton('Clear filters', onPressed: _clear),
        ],
      ),
    ),
  );

  Widget _createButton() {
    final text = _list.text.trim();
    return ZButton(
      text.isNotEmpty && _list.hits.isEmpty
          ? 'Create “$text”'
          : 'Create your own',
      kind: ZButtonKind.dashed,
      icon: ZIcon.add,
      onPressed: () => unawaited(_create()),
    );
  }

  Widget _bottom(BuildContext context) => ZNoteFloor(
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.z.line)),
      ),
      child: _centred(
        Padding(
          padding: EdgeInsets.fromLTRB(
            14,
            11,
            14,
            math.max(18, MediaQuery.paddingOf(context).bottom),
          ),
          child: ZButton(
            'Add ${countText(_list.picked.length, 'exercise')}',
            onPressed: () => Navigator.of(context).pop(_list.picked),
          ),
        ),
      ),
    ),
  );
}
