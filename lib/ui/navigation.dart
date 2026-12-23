import 'package:material_ui/material_ui.dart';

import '../domain/insights.dart';
import '../domain/wording.dart';
import '../theme/palettes.dart';
import '../theme/zenith_tokens.dart';
import 'controls.dart';
import 'icons.dart';

// Shells from F2 with the final sizes, labels and callbacks. C7 draws them.

enum ZTab { home, workouts, insights }

class ZTabBar extends StatelessWidget {
  const ZTabBar({required this.selected, required this.onSelected, super.key});
  final ZTab selected;
  final ValueChanged<ZTab> onSelected;

  static const _tabs = {
    ZTab.home: ('Home', ZIcon.home),
    ZTab.workouts: ('Workouts', ZIcon.workouts),
    ZTab.insights: ('Insights', ZIcon.insights),
  };

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Main',
      child: Container(
        constraints: BoxConstraints(minHeight: ZSize.tabBar + safeBottom),
        padding: EdgeInsets.only(top: 10, bottom: safeBottom),
        decoration: BoxDecoration(
          color: z.card,
          border: Border(top: BorderSide(color: z.line)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final MapEntry(key: tab, value: (label, icon))
                in _tabs.entries)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: tab == selected,
                  label: label,
                  onTap: () => onSelected(tab),
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelected(tab),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        Container(
                          width: 60,
                          height: 32,
                          alignment: Alignment.center,
                          decoration: ShapeDecoration(
                            color: tab == selected ? z.selected : null,
                            shape: const StadiumBorder(),
                          ),
                          child: ZGlyph(
                            icon,
                            size: 22,
                            color: tab == selected ? z.onSelected : z.inkSoft,
                          ),
                        ),
                        Text(
                          label,
                          style: ZText.tiny.copyWith(
                            color: tab == selected ? z.ink : z.inkSoft,
                            fontVariations: [
                              FontVariation(
                                'wght',
                                tab == selected ? 750 : 650,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Sits directly above the tab bar while a workout runs.
class ZRunningBar extends StatelessWidget {
  const ZRunningBar({
    required this.workoutName,
    required this.title,
    required this.subtitle,
    required this.cover,
    this.rest,
    this.restShare = 0,
    this.restOver = false,
    required this.onTap,
    super.key,
  });
  final String workoutName;
  final String title;
  final String subtitle;
  final Widget cover;
  final Duration? rest;
  final double restShare;
  final bool restOver;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final ink = restOver ? z.onAccent : z.onNight;
    final clock = restOver
        ? 'Go'
        : rest == null
        ? null
        : clockText(rest!);
    return Semantics(
      container: true,
      button: true,
      label: 'Back to $workoutName',
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: Container(
          clipBehavior: Clip.antiAlias,
          constraints: const BoxConstraints(minHeight: ZSize.runningBar),
          decoration: BoxDecoration(
            color: restOver ? z.accent : z.training,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(ZSize.cardCorner),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 18, 8),
                child: Row(
                  spacing: 12,
                  children: [
                    cover,
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: ZText.label.copyWith(color: ink)),
                          Text(
                            subtitle,
                            style: ZText.small.copyWith(
                              color: restOver ? ink : z.onNightSoft,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (clock != null)
                      Text(
                        clock,
                        style: ZText.title.copyWith(
                          color: restOver ? ink : z.accent,
                        ),
                      ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: restShare.clamp(0, 1),
                  child: Container(height: 4, color: z.accent),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The circle in the header that opens to the left.
class ZTimeframeButton extends StatefulWidget {
  const ZTimeframeButton({
    required this.value,
    required this.onChanged,
    super.key,
  });
  final Timeframe value;
  final ValueChanged<Timeframe> onChanged;

  @override
  State<ZTimeframeButton> createState() => _ZTimeframeButtonState();
}

class _ZTimeframeButtonState extends State<ZTimeframeButton> {
  var _open = false;

  void _setOpen(bool open) => setState(() => _open = open);

  @override
  Widget build(BuildContext context) {
    if (_open) {
      return TapRegion(
        onTapOutside: (_) => _setOpen(false),
        child: SizedBox(
          width: 248,
          child: ZSegments<Timeframe>(
            choices: [
              for (final frame in Timeframe.values) ZChoice(frame, frame.label),
            ],
            selected: widget.value,
            onChanged: (frame) {
              _setOpen(false);
              widget.onChanged(frame);
            },
          ),
        ),
      );
    }
    return Semantics(
      button: true,
      label: 'Timeframe, now ${widget.value.label}. Change it',
      onTap: () => _setOpen(true),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _setOpen(true),
        child: Container(
          width: ZSize.headerButton,
          height: ZSize.headerButton,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: context.z.card,
            shape: BoxShape.circle,
            boxShadow: ZShadows.header,
          ),
          child: Text(widget.value.short, style: ZText.smallStrong),
        ),
      ),
    );
  }
}
