import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../domain/insights.dart';
import '../../theme/palettes.dart';
import '../cover.dart';
import '../navigation.dart';

/// Every state of the components in navigation.dart.
class NavigationGallery extends StatefulWidget {
  const NavigationGallery({super.key});

  @override
  State<NavigationGallery> createState() => _NavigationGalleryState();
}

class _NavigationGalleryState extends State<NavigationGallery> {
  var _tab = ZTab.home;
  var _frame = Timeframe.days7;

  Widget _bar({
    String title = 'Overhead press',
    Duration? rest,
    bool restOver = false,
    Duration? elapsed,
  }) => ZRunningBar(
    workoutName: 'Push day',
    title: title,
    subtitle: 'Set 2 of 3',
    cover: const WorkoutCover(
      CoverSpec(style: CoverStyle.mosaic, color: CoverColor.orange),
      size: 48,
      ring: true,
    ),
    tint: context.art.running.coverTints[CoverColor.orange.index],
    rest: rest,
    restShare: rest == null ? 0 : 0.8,
    restOver: restOver,
    elapsed: elapsed,
    onTap: () {},
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      Align(
        alignment: Alignment.centerRight,
        child: ZTimeframeButton(
          value: _frame,
          onChanged: (frame) => setState(() => _frame = frame),
        ),
      ),
      _bar(),
      _bar(rest: const Duration(seconds: 72)),
      _bar(restOver: true),
      _bar(elapsed: const Duration(minutes: 48, seconds: 5)),
      _bar(
        title: 'Single-arm cable lateral raise behind the back',
        rest: const Duration(seconds: 90),
      ),
      ZTabBar(selected: _tab, onSelected: (tab) => setState(() => _tab = tab)),
    ],
  );
}
