import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';

/// One picture of the new app.
class Scene {
  const Scene(
    this.name, {
    this.page,
    this.variant = SampleVariant.full,
    this.act,
    this.grows = true,
    this.width = 390,
    this.still = false,
  });

  /// The name of the reference picture, for example `home--calendar`.
  final String name;

  /// The page to show. Null shows the app with its tabs.
  final Widget Function()? page;

  final SampleVariant variant;

  /// Brings the page into the state of the picture, for example by tapping.
  final Future<void> Function(WidgetTester tester)? act;

  /// False keeps the picture as high as the phone, for a page with a list that
  /// scrolls inside and would never be shown to its end.
  final bool grows;

  /// The width of the phone.
  final double width;

  /// Takes the picture as [act] left it, in the middle of an animation.
  final bool still;
}
