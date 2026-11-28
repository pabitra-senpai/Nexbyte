import 'package:material_ui/material_ui.dart';

/// The main column of a screen is never wider than this, so on a tablet or a phone held
/// sideways the content stays readable in the middle instead of stretching edge to edge.
const double kContentMaxWidth = 680;

/// From this width on (tablets, phones in landscape) the tabs sit in a bar on the left
/// instead of at the bottom.
const double kRailBreakpoint = 600;

/// Keeps [child] at most [maxWidth] wide and centers it. On narrow screens it does nothing.
///
/// Inside the frame the left and right safe-area padding (a camera cutout, for example) is
/// dropped, because the frame already keeps the content away from the screen edges.
class NxContentFrame extends StatelessWidget {
  const NxContentFrame({super.key, required this.child, this.maxWidth = kContentMaxWidth});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        if (!box.hasBoundedWidth || box.maxWidth <= maxWidth) return child;
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints.tightFor(
              width: maxWidth,
              height: box.hasBoundedHeight ? box.maxHeight : null,
            ),
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: true,
              removeRight: true,
              child: child,
            ),
          ),
        );
      },
    );
  }
}
