import 'package:material_ui/material_ui.dart';

/// Length of an animation, or zero when the phone asks for no animations
/// (Android "Remove animations" / "Reduce motion"). Every new animation in the app uses this.
Duration nxMotion(BuildContext context, int milliseconds) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : Duration(milliseconds: milliseconds);

/// The app's motion language: one set of lengths and curves, so the same kind of interaction
/// feels the same everywhere. Pass a length through [nxMotion] so "Remove animations" is respected.
abstract final class NxMotion {
  /// Press-in / press-out of a button or a tappable card.
  static const int press = 100;

  /// Small state changes: a switch, a radio dot, a chip, an icon colour.
  static const int quick = 220;

  /// Popups, sheets and full-screen route changes.
  static const int overlay = 250;

  /// A number or a bar settling on a new value.
  static const int settle = 400;

  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
}
