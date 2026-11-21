import 'package:material_ui/material_ui.dart';

/// Fades and slides its child in the first time it is built.
/// Later items (higher [index]) take a little longer, which gives a soft stagger.
class NxAppear extends StatelessWidget {
  const NxAppear({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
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
