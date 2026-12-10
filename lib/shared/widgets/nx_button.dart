import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'nx_pressable.dart';
import '../../core/motion.dart';

/// Primary lime button (at least 52px high, fully rounded pill). Pass `onPressed: null` to disable (shown as a faint lime outline button).
/// Shrinks slightly while pressed and gives a light haptic tap.
class NxButton extends StatefulWidget {
  const NxButton({super.key, required this.label, required this.onPressed, this.expand = true, this.palette});

  final String label;
  final VoidCallback? onPressed;
  final bool expand;

  /// Colors to use instead of the active theme's, for a surface that is dark in both themes.
  final AppPalette? palette;

  @override
  State<NxButton> createState() => _NxButtonState();
}

class _NxButtonState extends State<NxButton> {
  bool _pressed = false;

  void _set(bool v) {
    if (_pressed != v && widget.onPressed != null) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final onPressed = widget.onPressed;
    final colors = widget.palette ?? AppColors.palette;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: nxMotion(context, NxMotion.press),
        curve: Curves.easeOut,
        // minHeight, not height: a large system font makes the label wrap and the button grows with it.
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: 52, minWidth: widget.expand ? double.infinity : 0),
          child: FilledButton(
            onPressed: onPressed == null
                ? null
                : () {
                    nxHaptic(NxHaptic.light);
                    onPressed();
                  },
            style: FilledButton.styleFrom(
              backgroundColor: colors.lime,
              foregroundColor: colors.onLime,
              // A disabled button must still read as a button: a faint lime tint with a thin border
              // (the plain card color made it disappear into the card it sits on).
              disabledBackgroundColor: colors.limeSoft,
              disabledForegroundColor: colors.lime.withAlpha(0x99),
              side: onPressed == null ? BorderSide(color: colors.limeBorder) : null,
              minimumSize: const Size(0, 52),
              textStyle: AppText.button,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
            ),
            child: Text(widget.label),
          ),
        ),
      ),
    );
  }
}
