part of '../surfaces.dart';

ModalBottomSheetRoute<Object?>? _openSheet;

/// Opens a bottom sheet with grabber, title and content. Closes with a tap
/// outside, a swipe down, the back gesture, or by popping. A sheet opened from
/// a sheet replaces it. [bottom] stays in place while the content scrolls.
/// [above] is a soft line over the title, [subtitle] one below it, [titleEnd]
/// stands at the right. Without [scrolls] the content gets the whole width and
/// the height there is, and scrolls on its own.
Future<T?> showZSheet<T>(
  BuildContext context, {
  required String title,
  String? subtitle,
  required WidgetBuilder builder,
  WidgetBuilder? bottom,
  WidgetBuilder? titleEnd,
  String? above,
  bool scrolls = true,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = ModalBottomSheetRoute<T>(
    // The route would keep its colour when the phone turns dark meanwhile.
    builder: (sheet) => ColoredBox(
      color: sheet.z.card,
      child: _Sheet(
        title: title,
        subtitle: subtitle,
        builder: builder,
        bottom: bottom,
        titleEnd: titleEnd,
        above: above,
        scrolls: scrolls,
      ),
    ),
    capturedThemes: InheritedTheme.capture(
      from: context,
      to: navigator.context,
    ),
    barrierLabel: 'Close',
    modalBarrierColor: context.z.backdrop,
    backgroundColor: context.z.card,
    elevation: 0,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(ZSize.cardCorner),
      ),
    ),
    clipBehavior: Clip.antiAlias,
    constraints: const BoxConstraints(maxWidth: ZSize.maxContentWidth),
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: ZMotion.calm(context)
        ? AnimationStyle.noAnimation
        : const AnimationStyle(duration: ZMotion.sheet, curve: Curves.easeOut),
  );
  final old = _openSheet;
  _openSheet = route;
  if (old != null && old.isCurrent) old.navigator!.removeRoute(old);
  return navigator.push(route);
}

class _Sheet extends StatelessWidget {
  const _Sheet({
    required this.title,
    required this.subtitle,
    required this.builder,
    required this.bottom,
    required this.titleEnd,
    required this.above,
    required this.scrolls,
  });
  final String? above;
  final WidgetBuilder? titleEnd;
  final bool scrolls;
  final String title;
  final String? subtitle;
  final WidgetBuilder builder;
  final WidgetBuilder? bottom;

  static const _sides = EdgeInsets.symmetric(horizontal: 20);

  @override
  Widget build(BuildContext context) => Padding(
    // Above the keyboard.
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: Padding(
        padding: EdgeInsets.only(
          top: 10,
          bottom: math.max(24, MediaQuery.paddingOf(context).bottom),
        ),
        child: _Surface(
          ZSurface.white,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.z.grabber,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (above case final above?)
                Padding(
                  padding: _sides,
                  child: Text(
                    above,
                    style: ZText.small.copyWith(color: context.z.inkSoft),
                  ),
                ),
              Padding(padding: _sides, child: _title(context)),
              const SizedBox(height: 8),
              Flexible(child: _content()),
              if (bottom case final bottom?)
                // A note must not cover the button.
                ZNoteFloor(
                  child: Padding(
                    padding: _sides,
                    child: Builder(builder: bottom),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _title(BuildContext context) {
    final below = subtitle;
    final heading = Semantics(
      header: true,
      child: Text(
        title,
        // With large text two lines end before the variants of a name differ.
        maxLines: hasLargeText(context) ? 6 : 2,
        overflow: TextOverflow.ellipsis,
        style: ZText.heading,
      ),
    );
    final name = below == null
        ? heading
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading,
              Text(
                below,
                style: ZText.small.copyWith(color: context.z.inkSoft),
              ),
            ],
          );
    final end = titleEnd;
    if (end == null) return name;
    return Row(
      spacing: ZSize.gap,
      children: [
        Expanded(child: name),
        Builder(builder: end),
      ],
    );
  }

  Widget _content() => scrolls
      ? SingleChildScrollView(
          padding: _sides,
          child: Builder(builder: builder),
        )
      : Builder(builder: builder);
}
