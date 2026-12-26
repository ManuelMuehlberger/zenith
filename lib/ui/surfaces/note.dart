part of '../surfaces.dart';

OverlayEntry? _note;
final _floors = <_ZNoteFloorState>{};

/// The note above the tab bar or bottom button. With [onUndo] it stays 5
/// seconds, else 3.5. A new note replaces the old one. [icon] stands before the
/// text. Call it with a context that is still shown, for example before a pop.
void showZNote(
  BuildContext context,
  String text, {
  VoidCallback? onUndo,
  ZIcon? icon,
}) => showZNoteOn(
  Overlay.of(context, rootOverlay: true),
  text,
  onUndo: onUndo,
  icon: icon,
);

/// [showZNote] for where no context inside [overlay] is at hand, such as after
/// a page is closed or before the first one is built.
void showZNoteOn(
  OverlayState overlay,
  String text, {
  VoidCallback? onUndo,
  ZIcon? icon,
}) {
  _removeNote();
  final entry = OverlayEntry(
    builder: (_) => _Note(text: text, onUndo: onUndo, icon: icon),
  );
  _note = entry;
  overlay.insert(entry);
}

void _removeNote() {
  final note = _note;
  _note = null;
  note
    ?..remove()
    ..dispose();
}

/// Marks a bar at the bottom of the screen. Notes float above it while it is
/// shown.
class ZNoteFloor extends StatefulWidget {
  const ZNoteFloor({required this.child, super.key});
  final Widget child;

  @override
  State<ZNoteFloor> createState() => _ZNoteFloorState();
}

class _ZNoteFloorState extends State<ZNoteFloor> {
  /// False on a page that is covered or on another tab.
  var _shown = true;

  /// From the top of the bar to the bottom of the screen.
  double get _height {
    final box = context.findRenderObject() as RenderBox?;
    if (!_shown || box == null || !box.attached || !box.hasSize) return 0;
    final screen = MediaQuery.sizeOf(context).height;
    return screen - box.localToGlobal(Offset.zero).dy;
  }

  @override
  void initState() {
    super.initState();
    _floors.add(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _shown = TickerMode.valuesOf(context).enabled;
  }

  @override
  void dispose() {
    _floors.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Note extends StatefulWidget {
  const _Note({required this.text, required this.onUndo, required this.icon});
  final String text;
  final VoidCallback? onUndo;
  final ZIcon? icon;

  @override
  State<_Note> createState() => _NoteState();
}

class _NoteState extends State<_Note> {
  late final Timer _timer;
  var _floor = 0.0;

  @override
  void initState() {
    super.initState();
    _timer = Timer(
      Duration(milliseconds: widget.onUndo == null ? 3500 : 5000),
      _removeNote,
    );
    _floor = _highestFloor();
    WidgetsBinding.instance.addPostFrameCallback(_follow);
  }

  double _highestFloor() => _floors.fold(
    0,
    (highest, floor) => math.max(highest, floor.mounted ? floor._height : 0),
  );

  /// The bars can change while the note is shown, for example after a pop.
  /// This runs after each frame and asks for none itself.
  void _follow(Duration _) {
    if (!mounted) return;
    final floor = _highestFloor();
    if (floor != _floor) setState(() => _floor = floor);
    WidgetsBinding.instance.addPostFrameCallback(_follow);
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final covered = math.max(_floor, MediaQuery.viewInsetsOf(context).bottom);
    return Positioned(
      left: ZSize.margin,
      right: ZSize.margin,
      bottom: math.max(
        covered + 16,
        math.max(24, MediaQuery.paddingOf(context).bottom),
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: ZMotion.calm(context) ? Duration.zero : ZMotion.note,
        curve: Curves.easeOut,
        builder: (context, shown, child) => Opacity(
          opacity: shown,
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - shown)),
            child: child,
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: ZSize.maxContentWidth - 2 * ZSize.margin,
            ),
            child: Semantics(
              container: true,
              liveRegion: true,
              child: _pill(context, z),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(BuildContext context, ZColors z) => Container(
    constraints: const BoxConstraints(minHeight: ZSize.button),
    padding: EdgeInsets.fromLTRB(20, 6, widget.onUndo == null ? 20 : 6, 6),
    decoration: BoxDecoration(
      color: z.note,
      borderRadius: BorderRadius.circular(ZSize.cardCorner),
      boxShadow: context.art.shadows.note,
    ),
    child: DefaultTextStyle(
      style: ZText.body.copyWith(color: z.onNight),
      child: Row(
        children: [
          if (widget.icon case final icon?) ...[
            ZGlyph(icon, size: 20, color: z.onNight),
            const SizedBox(width: 10),
          ],
          Expanded(child: Text(widget.text)),
          if (widget.onUndo case final undo?) ...[
            const SizedBox(width: 12),
            _UndoButton(
              onTap: () {
                _removeNote();
                undo();
              },
            ),
          ],
        ],
      ),
    ),
  );
}

class _UndoButton extends StatelessWidget {
  const _UndoButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    onTap: onTap,
    child: ZPress(
      onTap: onTap,
      corner: 22,
      onDark: true,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: ZSize.touch,
          minWidth: ZSize.touch,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: context.z.noteButton,
          borderRadius: BorderRadius.circular(22),
        ),
        child: const Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text('Undo', style: ZText.label),
        ),
      ),
    ),
  );
}
