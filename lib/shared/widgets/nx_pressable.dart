import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';

/// Shrinks its child a little while a finger is down on it (the same feel as [NxButton]).
/// It only listens to the pointer, so taps, ripples and long presses inside keep working.
class NxPressable extends StatefulWidget {
  const NxPressable({super.key, required this.child, this.scale = 0.96});

  final Widget child;
  final double scale;

  @override
  State<NxPressable> createState() => _NxPressableState();
}

class _NxPressableState extends State<NxPressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1.0,
        duration: nxMotion(context, 100),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
