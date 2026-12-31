import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/insights.dart';
import '../domain/wording.dart';
import '../theme/palettes.dart';
import '../theme/zenith_tokens.dart';
import 'icons.dart';
import 'press.dart';
import 'text_scale.dart';

part 'navigation/running_bar.dart';
part 'navigation/timeframe.dart';

enum ZTab { home, workouts, insights }

/// 80 high, more with large text or a safe area below. Tapping the current tab
/// reports it too, so that the page can scroll to the top.
class ZTabBar extends StatelessWidget {
  const ZTabBar({
    required this.selected,
    required this.onSelected,
    this.joined = false,
    super.key,
  });
  final ZTab selected;
  final ValueChanged<ZTab> onSelected;

  /// The running bar sits on it. The two are one piece without a line.
  final bool joined;

  static const _tabs = {
    ZTab.home: ('Home', ZIcon.home),
    ZTab.workouts: ('Workouts', ZIcon.workouts),
    ZTab.insights: ('Insights', ZIcon.insights),
  };

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Main',
      child: Container(
        constraints: const BoxConstraints(minHeight: ZSize.tabBar),
        // The line at the top counts to the padding above.
        padding: EdgeInsets.only(top: 10, bottom: safeBottom),
        decoration: BoxDecoration(
          color: context.z.card,
          border: joined
              ? null
              : Border(top: BorderSide(color: context.z.line)),
        ),
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: ZSize.maxContentWidth),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final tab in ZTab.values)
                  Expanded(child: _tab(context, tab)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, ZTab tab) {
    final z = context.z;
    final (label, icon) = _tabs[tab]!;
    final current = tab == selected;
    return Semantics(
      container: true,
      button: true,
      selected: current,
      label: label,
      onTap: () => onSelected(tab),
      excludeSemantics: true,
      child: ZPress.custom(
        onTap: () => onSelected(tab),
        builder: (focused) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(
              foregroundPainter: focused ? ZFocusRing(z.ink, 16) : null,
              child: Container(
                width: 60,
                height: 32,
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                  color: current ? z.selected : null,
                  shape: const StadiumBorder(),
                ),
                child: ZGlyph(
                  icon,
                  size: 22,
                  color: current ? z.onSelected : z.inkSoft,
                ),
              ),
            ),
            const SizedBox(height: 4),
            // Shrinks instead of breaking a word on narrow screens.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                softWrap: false,
                style: ZText.tiny.copyWith(
                  color: current ? z.ink : z.inkSoft,
                  fontVariations: [FontVariation('wght', current ? 750 : 650)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
