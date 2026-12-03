import 'package:material_ui/material_ui.dart';

/// Fades and slides its child in the first time it is built.
/// Later items (higher [index]) take a little longer, which gives a soft stagger.
///
/// Only the first [maxAnimated] items animate: those are the ones on screen when a page
/// opens. A list builds its other rows while it is being scrolled, and a fade (an
/// off-screen layer) on every row that scrolls into view made scrolling stutter.
class NxAppear extends StatelessWidget {
  const NxAppear({super.key, required this.child, this.index = 0});

  static const maxAnimated = 8;

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    if (index >= maxAnimated || MediaQuery.disableAnimationsOf(context)) return child;
    final ms = 240 + (index.clamp(0, 6) * 60);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: ms),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 16), child: child),
      ),
      child: child,
    );
  }
}
