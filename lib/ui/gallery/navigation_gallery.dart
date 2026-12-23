import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../theme/zenith_tokens.dart';
import '../icons.dart';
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

  Widget _bar({Duration? rest, bool restOver = false}) => ZRunningBar(
    workoutName: 'Push day',
    title: 'Overhead press',
    subtitle: 'Set 2 of 3',
    cover: ZGlyph(ZIcon.cover, size: ZSize.coverInRow, color: context.z.accent),
    rest: rest,
    restShare: rest == null ? 0 : 0.6,
    restOver: restOver,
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
      ZTabBar(selected: _tab, onSelected: (tab) => setState(() => _tab = tab)),
    ],
  );
}
