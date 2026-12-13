/// The corner radius scale (UI checklist M-12). Surfaces use one of these steps instead of a
/// number of their own. Tiny radii of bars, dots and icon strokes, and radii that are half of an
/// element's height (a round button), stay as they are.
abstract final class AppRadius {
  /// Cards, rows grouped in a card, popups' inner blocks, the floating bars.
  static const double card = 24;

  /// Bottom sheets, dialogs, toasts and other large floating panels.
  static const double sheet = 28;

  /// A fully rounded pill (chips, buttons, tags).
  static const double pill = 999;
}
