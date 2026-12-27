import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import 'pile.dart';
import 'shelves.dart';
import 'slip.dart';
import 'workouts_selection.dart';

enum PlaceKind {
  /// Among the workouts of an open folder, or outside of folders.
  list,

  /// In a closed folder, at its end.
  folder,

  /// In a folder that does not exist yet.
  newFolder,

  /// Among the folders.
  folders,
}

/// Where what is carried would go. [index] counts what shows there, without
/// what is carried.
typedef Place = ({PlaceKind kind, String? folder, int index});

/// A workout or a folder under the finger.
class Held {
  const Held(this.id, this.grip, this.size, {required this.isFolder});
  final String id;
  final bool isFolder;

  /// Where the finger took it, from its top left corner.
  final Offset grip;

  /// Closed, as it is carried.
  final Size size;
}

/// Carries a workout or a folder to another place on the Workouts page.
///
/// It decides where it would go from where everything lies without it, so that
/// the room that opens for it never changes the answer. Until it is let go,
/// nothing is stored, and the page only hides it and holds its room open.
class Carry extends ChangeNotifier {
  Carry({
    required TickerProvider vsync,
    required this.selection,
    required this.onMove,
    required this.onNewFolder,
  }) {
    settling = AnimationController(vsync: vsync, duration: ZMotion.sheet)
      ..addStatusListener((status) {
        if (status.isCompleted) _commit();
      });
  }

  final WorkoutsSelection selection;

  /// Something has a new place, which has to be stored. Call [stored] then.
  final ValueChanged<Move> onMove;

  /// The workout with this id was let go on "New folder".
  final ValueChanged<String> onNewFolder;

  /// How fast the page follows at its edges, and twice how far from them. It
  /// waits until the finger moves, which can be there from the start.
  static const _scrollSpeed = 30.0;
  static const _edge = 56.0;
  static const _still = 12.0;

  /// The room between folders.
  static const _gap = 14.0;

  /// The page with everything on it, and the inside of each folder.
  final page = GlobalKey();
  final _folders = <String, GlobalKey>{};
  GlobalKey inside(String folder) =>
      _folders.putIfAbsent(folder, GlobalKey.new);

  /// What the page shows now.
  Shelves shelves = (loose: const [], folders: const []);

  /// From here to the place, once it was let go.
  late final AnimationController settling;

  /// The finger on the screen.
  final finger = ValueNotifier(Offset.zero);

  Held? get held => _held;
  Held? _held;

  Place? get target => _target;
  Place? _target;
  late Place _origin;

  /// Changes whenever something gets another place, see [PileColumn.turn].
  int get turn => _turn;
  var _turn = 0;

  /// What was moved and is not stored yet.
  Move? get pending => _pending;
  Move? _pending;

  final _opened = <String>{};
  var _looseOpen = false;

  /// The card that is carried was open.
  var _wasOpen = false;
  var _calm = false;

  /// What is carried is this much below its room.
  var _bias = 0.0;

  /// The page moves by itself or is not laid out yet.
  var _waits = false;
  var _start = Offset.zero;

  /// The page goes on below the bar of a running workout by this much. Its
  /// lower edge is where the bar begins.
  var _covered = 0.0;
  var _moved = false;
  Timer? _timer;
  EdgeDraggingAutoScroller? _scroller;
  OverlayEntry? _ghost;

  /// Whether the room at the end of the workouts outside of folders is there.
  /// For one out of a folder it comes when it is first carried there.
  bool get looseOpen => _held != null && !_held!.isFolder && _looseOpen;

  /// Whether a folder is open, or opened itself below the finger.
  bool isOpen(String folder) =>
      selection.openFolder == folder || _opened.contains(folder);

  /// Whether it would go into this folder.
  bool aimsAt(String folder) => _held != null && _target?.folder == folder;

  /// It would go into something closed, which it must not cover.
  bool get isSmall =>
      _target?.kind == PlaceKind.folder || _target?.kind == PlaceKind.newFolder;

  /// The ids in a folder, or outside of folders, without what is carried.
  List<String> showing(String? folder) => [
    for (final plan
        in folder == null
            ? shelves.loose
            : shelves.folders
                  .firstWhere((shelf) => shelf.folder.id == folder)
                  .plans)
      if (plan.id != _held?.id) plan.id,
  ];

  /// Before which of [ids], all that are listed there, its room is.
  int childAt(List<String> ids, {String? folder, bool folders = false}) {
    final shows = [
      for (final id in ids)
        if (id != _held?.id) id,
    ];
    final aimed =
        _target!.folder == folder &&
        _target!.kind == (folders ? PlaceKind.folders : PlaceKind.list);
    final next = aimed ? shows.elementAtOrNull(_target!.index) : null;
    return next == null ? ids.length : ids.indexOf(next);
  }

  /// The folders without the one that is carried.
  List<String> get showingFolders => [
    for (final shelf in shelves.folders)
      if (shelf.folder.id != _held?.id) shelf.folder.id,
  ];

  RenderPile? _pile(GlobalKey key) =>
      key.currentContext?.findRenderObject() as RenderPile?;

  // PICKING UP

  /// Picks up the workout [id] by its [head], the part a closed card shows.
  void pickPlan(String id, BuildContext head, Offset at, WidgetBuilder ghost) {
    if (_held != null || _pending != null) return;
    final box = head.findRenderObject()! as RenderBox;
    final from = shelves.folders
        .where((shelf) => shelf.plans.any((plan) => plan.id == id))
        .firstOrNull;
    final plans = from?.plans ?? shelves.loose;
    _pick(
      Held(id, at - box.localToGlobal(Offset.zero), box.size, isFolder: false),
      (
        kind: PlaceKind.list,
        folder: from?.folder.id,
        index: plans.indexWhere((plan) => plan.id == id),
      ),
      at,
      head,
      ghost,
    );
  }

  /// Picks up the folder [id] by its [pocket]. It closes.
  void pickFolder(
    String id,
    BuildContext pocket,
    Offset at,
    WidgetBuilder ghost,
  ) {
    if (_held != null || _pending != null) return;
    final box = pocket.findRenderObject()! as RenderBox;
    final index = shelves.folders.indexWhere((shelf) => shelf.folder.id == id);
    final edges = _edges(shelves.folders[index].plans.length);
    _pick(
      Held(
        id,
        at - box.localToGlobal(Offset(0, -edges)),
        Size(box.size.width, box.size.height + edges),
        isFolder: true,
      ),
      (kind: PlaceKind.folders, folder: null, index: index),
      at,
      pocket,
      ghost,
    );
    if (selection.openFolder == id) selection.swapFolder(null);
  }

  void _pick(
    Held held,
    Place origin,
    Offset at,
    BuildContext context,
    WidgetBuilder ghost,
  ) {
    unawaited(HapticFeedback.mediumImpact());
    _calm = ZMotion.calm(context);
    _wasOpen = selection.openPlan == held.id;
    selection.settle(closing: held.id);
    _held = held;
    _target = _origin = origin;
    _looseOpen = origin.kind == PlaceKind.list && origin.folder == null;
    _opened.clear();
    _bias = 0;
    _start = at;
    _moved = false;
    finger.value = at;
    settling.value = 0;
    if (Scrollable.maybeOf(context) case final scrollable?) {
      _covered = MediaQuery.paddingOf(scrollable.context).bottom;
      _scroller = EdgeDraggingAutoScroller(
        scrollable,
        velocityScalar: _scrollSpeed,
        onScrollViewScrolled: () => follow(finger.value),
      );
      _afterLayout(() => _align(scrollable.position));
    }
    _ghost = OverlayEntry(builder: ghost);
    Overlay.of(context).insert(_ghost!);
    _change();
  }

  /// Brings its room under the finger. The page is another one than before when
  /// cards were pushed together at the top or when the folder itself closed.
  void _align(ScrollPosition scroll) {
    final room = _room;
    if (room == null) return;
    final away = finger.value.dy - _held!.grip.dy - room.dy;
    final to = (scroll.pixels - away).clamp(
      scroll.minScrollExtent,
      scroll.maxScrollExtent,
    );
    _bias = away - (scroll.pixels - to);
    if ((scroll.pixels - to).abs() < 1) return;
    if (_calm) return scroll.jumpTo(to);
    _waits = true;
    final held = _held;
    unawaited(
      scroll
          .animateTo(to, duration: ZMotion.card, curve: ZMotion.settle)
          .whenComplete(() {
            if (_held != held) return;
            _waits = false;
            follow(finger.value);
          }),
    );
  }

  // ON THE WAY

  void follow(Offset at) {
    if (_held == null || settling.isAnimating) return;
    finger.value = at;
    if (_waits) return;
    _moved = _moved || (at - _start).distance > _still;
    if (_moved) {
      _scroller?.startAutoScrollIfNecessary(
        Rect.fromLTWH(at.dx, at.dy - _edge / 2, 1, _edge + _covered),
      );
    }
    final place = _placeAt(at);
    if (place != null && place != _target) _aim(place);
  }

  void _aim(Place place) {
    unawaited(HapticFeedback.lightImpact());
    _target = place;
    if (place.kind == PlaceKind.list && place.folder == null) _looseOpen = true;
    _timer?.cancel();
    if (place.kind == PlaceKind.folder) {
      _timer = Timer(ZMotion.folderWaits, () => _open(place.folder!));
    }
    _afterLayout(() {});
    _change();
  }

  /// A folder the finger stays on opens, to choose the place in it.
  void _open(String folder) {
    _opened.add(folder);
    _target = (
      kind: PlaceKind.list,
      folder: folder,
      index: showing(folder).length,
    );
    _afterLayout(() {});
    _change();
  }

  /// The page has changed below a finger that may rest, as a folder is open now.
  void aimAgain() {
    if (_held != null) _afterLayout(() => follow(finger.value));
  }

  /// The next event may come before the page shows the new places.
  void _afterLayout(VoidCallback then) {
    _waits = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_held == null) return;
      _waits = false;
      then();
    });
  }

  void _change() {
    _turn++;
    notifyListeners();
  }

  Place? _placeAt(Offset at) {
    final pile = _pile(page);
    if (pile == null) return null;
    final y = pile.globalToLocal(at).dy - _bias;
    return _held!.isFolder ? _amongFolders(pile, y) : _forPlan(pile, y);
  }

  Place _forPlan(RenderPile pile, double y) {
    final first = shelves.loose.length;
    // Below the folders is the new one.
    var at = shelves.folders.length;
    while (at >= 0 && y < pile.spotOf(first + at).top + _reach(at)) {
      at--;
    }
    if (at < 0) {
      return (kind: PlaceKind.list, folder: null, index: _index(null, y));
    }
    if (at == shelves.folders.length) {
      return (kind: PlaceKind.newFolder, folder: null, index: 0);
    }
    final id = shelves.folders[at].folder.id;
    return isOpen(id)
        ? (
            kind: PlaceKind.list,
            folder: id,
            index: _index(id, y - pile.spotOf(first + at).top),
          )
        : (kind: PlaceKind.folder, folder: id, index: 0);
  }

  /// How far below the top of the folder [at] what is before it still reaches.
  /// With no workout before an open first folder, nothing else is there to aim
  /// at: it is enough to pull a card over the top of the folder.
  double _reach(int at) {
    final alone = at == 0 && !_looseOpen && showing(null).isEmpty;
    return alone &&
            shelves.folders.isNotEmpty &&
            isOpen(shelves.folders.first.folder.id)
        ? (_held!.grip.dy - _still).clamp(-_gap / 2, _gap)
        : -_gap / 2;
  }

  /// The place among the workouts of a list for a finger at [y] in it.
  int _index(String? folder, double y) {
    final pile = _pile(folder == null ? page : inside(folder))!;
    final all = folder == null
        ? shelves.loose
        : shelves.folders.firstWhere((s) => s.folder.id == folder).plans;
    final last = showing(folder).lastOrNull;
    var top = 0.0;
    var index = 0;
    for (final (child, plan) in all.indexed) {
      if (plan.id == _held!.id) continue;
      final under = folder == null && plan.id == last ? 0 : ZSize.cardCorner;
      final height = pile.spotOf(child).height - under;
      // Half of an open card belongs to the place before it.
      final open = selection.openPlan == plan.id;
      if (y < top + (open ? height / 2 : height)) return index;
      top += height;
      index++;
    }
    return index;
  }

  Place _amongFolders(RenderPile pile, double y) {
    final middle = y - _held!.grip.dy + _held!.size.height / 2;
    var index = 0;
    double? top;
    for (final (at, shelf) in shelves.folders.indexed) {
      if (shelf.folder.id == _held!.id) continue;
      final spot = pile.spotOf(shelves.loose.length + at);
      top ??= _target!.index == 0 ? pile.slotTop! : spot.top;
      if (middle > top + spot.height / 2) index++;
      top += spot.height + _gap;
    }
    return (kind: PlaceKind.folders, folder: null, index: index);
  }

  // LETTING GO

  void drop() {
    if (_held == null || settling.isAnimating) return;
    _scroller?.stopAutoScroll();
    _timer?.cancel();
    if (_target!.kind == PlaceKind.newFolder) {
      // It goes back, until the folder has a name.
      final id = _held!.id;
      _aim(_origin);
      onNewFolder(id);
    }
    if (_calm) return _commit();
    unawaited(settling.forward(from: 0));
  }

  /// The gesture was taken away: it goes back to where it was.
  void giveUp() {
    if (_held == null || settling.isAnimating) return;
    if (_target != _origin) _aim(_origin);
    drop();
  }

  /// Ends at once, for example because the page is not shown any more.
  void end() {
    if (_held == null) return;
    _clear();
    _change();
  }

  void _clear() {
    _scroller?.stopAutoScroll();
    _scroller = null;
    _timer?.cancel();
    settling.value = 0;
    _ghost
      ?..remove()
      ..dispose();
    _ghost = null;
    _held = _target = null;
    _opened.clear();
    _waits = false;
  }

  void _commit() {
    final target = _target;
    if (target == null) return;
    final move = target == _origin ? null : _moveTo(target);
    if (move == null && _wasOpen) selection.togglePlan(_held!.id);
    _closeFolders(target);
    _clear();
    _pending = move;
    _change();
    if (move != null) onMove(move);
  }

  Move _moveTo(Place place) {
    final id = _held!.id;
    if (_held!.isFolder) {
      return FolderMove(id, showingFolders.elementAtOrNull(place.index));
    }
    return PlanMove(
      id,
      place.kind == PlaceKind.list
          ? showing(place.folder).elementAtOrNull(place.index)
          : null,
      folderId: place.folder,
    );
  }

  /// One folder stays open: the one it was put into by place, or else the one
  /// that was open. What closes above the place must not carry it away.
  void _closeFolders(Place target) {
    final stays = target.kind == PlaceKind.list && target.folder != null
        ? target.folder
        : selection.openFolder;
    final place = _held!.isFolder
        ? 0
        : shelves.folders.indexWhere((s) => s.folder.id == target.folder);
    var closing = 0.0;
    for (final shelf in shelves.folders.take(math.max(0, place))) {
      final id = shelf.folder.id;
      final pile = _pile(inside(id));
      if (id == stays || !isOpen(id) || pile == null) continue;
      final pocket = pile.spotOf(shelf.plans.length).height;
      closing += pile.size.height - pocket - _edges(showing(id).length);
    }
    final scroll = Scrollable.maybeOf(page.currentContext!)?.position;
    if (scroll != null && closing > 0) {
      final to = math.max(scroll.minScrollExtent, scroll.pixels - closing);
      if (_calm) {
        scroll.jumpTo(to);
      } else {
        unawaited(
          scroll.animateTo(to, duration: ZMotion.folder, curve: ZMotion.settle),
        );
      }
    }
    selection.swapFolder(stays);
  }

  /// [Move] is stored, or could not be.
  void stored() {
    if (_pending == null) return;
    _pending = null;
    _change();
  }

  /// Lets the next change of the workouts slide.
  void slideNext() => _turn++;

  /// Moves something without a finger, such as with a screen reader.
  void step(Move move) {
    if (_held != null || _pending != null) return;
    selection.settle();
    _pending = move;
    _change();
    onMove(move);
  }

  // WHAT IS CARRIED, ON THE SCREEN

  /// The upper edges of the workouts in a closed folder.
  static double _edges(int count) =>
      math.min(count, Slip.peeks) * (Slip.edge - ZSize.cardCorner);

  /// Its room on the screen, where it ends up.
  Offset? get _room {
    final pile = _pile(page);
    if (pile == null || _target == null) return null;
    final folder = _target!.folder;
    var top = pile.slotTop;
    if (folder != null) {
      final at = shelves.folders.indexWhere((s) => s.folder.id == folder);
      final spot = pile.spotOf(shelves.loose.length + at);
      top = _target!.kind == PlaceKind.folder
          ? spot.top + spot.height - _held!.size.height
          : spot.top + (_pile(inside(folder))?.slotTop ?? 0);
    }
    return top == null ? null : pile.localToGlobal(Offset(0, top));
  }

  /// The top left corner of what is carried.
  Offset get at {
    final held = _held!;
    final pile = _pile(page);
    final left = pile?.localToGlobal(Offset.zero).dx ?? 0;
    final aside = (finger.value.dx - _start.dx) * (held.isFolder ? 0.25 : 1);
    final here = Offset(left + aside, finger.value.dy - held.grip.dy);
    final room = settling.value == 0 ? null : _room;
    if (room == null) return here;
    return Offset.lerp(
      here,
      room,
      Curves.easeOutCubic.transform(settling.value),
    )!;
  }

  @override
  void dispose() {
    if (_held != null) _clear();
    settling.dispose();
    finger.dispose();
    super.dispose();
  }
}
