import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../ui/controls.dart';
import '../ui/gallery/charts_gallery.dart';
import '../ui/gallery/controls_gallery.dart';
import '../ui/gallery/cover_gallery.dart';
import '../ui/gallery/figure_gallery.dart';
import '../ui/gallery/icons_gallery.dart';
import '../ui/gallery/medals_gallery.dart';
import '../ui/gallery/navigation_gallery.dart';
import '../ui/gallery/surfaces_gallery.dart';
import '../ui/gallery/training_gallery.dart';
import '../ui/surfaces.dart';

/// One entry per component file.
const galleries = <String, Widget>{
  'Icons': IconsGallery(),
  'Controls': ControlsGallery(),
  'Surfaces': SurfacesGallery(),
  'Navigation': NavigationGallery(),
  'Figure': FigureGallery(),
  'Covers': CoverGallery(),
  'Training': TrainingGallery(),
  'Charts': ChartsGallery(),
  'Medals': MedalsGallery(),
};

// policy: allow-public-api part of the sample app.
class GalleryPage extends StatelessWidget {
  const GalleryPage({super.key});

  @override
  Widget build(BuildContext context) => ZPage(
    header: const ZHeader(title: 'Gallery'),
    children: [
      for (final MapEntry(key: name, value: gallery) in galleries.entries)
        ZCard(
          child: ZRow(
            title: name,
            arrow: true,
            divider: false,
            onTap: () => unawaited(
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      GalleryDetailPage(title: name, gallery: gallery),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// One gallery at 100% or 200% text.
// policy: allow-public-api part of the sample app.
class GalleryDetailPage extends StatefulWidget {
  const GalleryDetailPage({
    required this.title,
    required this.gallery,
    super.key,
  });
  final String title;
  final Widget gallery;

  @override
  State<GalleryDetailPage> createState() => _GalleryDetailPageState();
}

class _GalleryDetailPageState extends State<GalleryDetailPage> {
  var _scale = 1.0;

  @override
  Widget build(BuildContext context) => ZPage(
    header: ZHeader(title: widget.title),
    children: [
      ZSegments<double>(
        choices: const [ZChoice(1, '100% text'), ZChoice(2, '200% text')],
        selected: _scale,
        onChanged: (scale) => setState(() => _scale = scale),
      ),
      MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(_scale)),
        child: widget.gallery,
      ),
    ],
  );
}
