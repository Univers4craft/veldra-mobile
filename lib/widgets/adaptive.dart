import 'dart:ui' show DisplayFeatureType;

import 'package:material_ui/material_ui.dart';

/// Tailles d'écran : téléphone, téléphone plié ou tablette, écran large.
///
/// Tout se lit dans MediaQuery, qui change à chaud : déplier un Galaxy Fold
/// ou tourner une tablette réorganise l'écran sans le recharger (l'activité
/// Android déclare gérer ces changements elle-même).
class Adaptive {
  Adaptive._();

  /// À partir de cette largeur : rail de navigation sur le côté.
  static const double medium = 600;

  /// À partir de cette largeur : deux volets côte à côte.
  static const double expanded = 840;

  static bool isMedium(BuildContext context) => MediaQuery.sizeOf(context).width >= medium;
  static bool isExpanded(BuildContext context) => MediaQuery.sizeOf(context).width >= expanded;

  /// Pli ou charnière verticale (écran pliant ouvert en livre), s'il y en a.
  static Rect? verticalFold(BuildContext context) {
    for (final f in MediaQuery.displayFeaturesOf(context)) {
      if (f.type == DisplayFeatureType.cutout) continue;
      if (f.bounds.height >= f.bounds.width) return f.bounds;
    }
    return null;
  }
}

/// Deux volets côte à côte sur grand écran, un seul sinon.
///
/// Sur un pliant ouvert à demi (posture « livre »), la séparation suit le
/// pli : rien ne tombe dedans. Sinon, le premier volet a une largeur fixe.
class TwoPane extends StatelessWidget {
  const TwoPane({super.key, required this.first, required this.second, this.firstWidth = 360});

  final Widget first;
  final Widget second;
  final double firstWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final fold = Adaptive.verticalFold(context);
        final split = fold != null && fold.left > 200 && fold.right < box.maxWidth - 200 ? fold.left : firstWidth;
        final gap = fold != null && split == fold.left ? fold.width : 0.0;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: split, child: first),
            if (gap > 0) SizedBox(width: gap) else const VerticalDivider(width: 1),
            Expanded(child: second),
          ],
        );
      },
    );
  }
}

/// Limite la largeur d'un contenu de lecture sur les grands écrans.
class ReadableWidth extends StatelessWidget {
  const ReadableWidth({super.key, required this.child, this.maxWidth = 960});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}
