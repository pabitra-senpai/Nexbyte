import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';

/// The one place that decides how the app feels under a finger.
///  * [light]: a button that does something (Continue, Done, Paste a link).
///  * [selection]: a switch, a tab or a choice that changes a state.
///  * [error]: the app refuses what was just asked (used together with a shake).
enum NxHaptic { none, light, selection, error }

/// Gives the haptic tick of [kind]. Every widget and screen calls this instead of using
/// `HapticFeedback` itself, so the feel of the app can be changed in this one place.
void nxHaptic(NxHaptic kind) {
  switch (kind) {
    case NxHaptic.none:
      break;
    case NxHaptic.light:
      HapticFeedback.lightImpact();
    case NxHaptic.selection:
      HapticFeedback.selectionClick();
    case NxHaptic.error:
      // A refused action (a link that cannot be used): firmer than a tap, still short.
      HapticFeedback.mediumImpact();
  }
}

/// Shrinks its child a little while a finger is down on it (the same feel as [NxButton]).
/// It only listens to the pointer, so taps, ripples and long presses inside keep working.
///
/// With [haptic] it also gives that tick when the finger is lifted after a normal tap (it did not
/// move away and was not held down long), so the child needs no haptic call of its own.
class NxPressable extends StatefulWidget {
  const NxPressable({super.key, required this.child, this.scale = 0.96, this.haptic = NxHaptic.none});

  final Widget child;
  final double scale;
  final NxHaptic haptic;

  @override
  State<NxPressable> createState() => _NxPressableState();
}

class _NxPressableState extends State<NxPressable> {
  bool _down = false;
  Offset? _start;
  DateTime? _startedAt;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  /// A finger that moves further than this, or stays down longer than [_held], is not a tap
  /// (the same limits Flutter uses for taps).
  static const double _slop = 18;
  static const Duration _held = Duration(milliseconds: 500);

  void _onDown(Offset position) {
    _start = position;
    _startedAt = DateTime.now();
    _set(true);
  }

  void _onUp(Offset position) {
    _set(false);
    final start = _start;
    final at = _startedAt;
    _start = null;
    _startedAt = null;
    if (widget.haptic == NxHaptic.none || start == null || at == null) return;
    final isTap = (position - start).distance <= _slop && DateTime.now().difference(at) < _held;
    if (isTap) nxHaptic(widget.haptic);
  }

  void _onCancel() {
    _start = null;
    _startedAt = null;
    _set(false);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (e) => _onDown(e.position),
      onPointerUp: (e) => _onUp(e.position),
      onPointerCancel: (_) => _onCancel(),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1.0,
        duration: nxMotion(context, 100),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
