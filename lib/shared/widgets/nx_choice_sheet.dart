import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text.dart';
import 'nx_glass.dart';
import 'nx_radio_row.dart';
import '../../core/motion.dart';

/// The app's popup card: centered, rounded, a solid surface with a soft shadow
/// (liquid glass when [NxGlass.liquid] is on).
/// It fades and scales in (and out). Returns whatever the card pops with, or null if dismissed.
Future<T?> showNxPopup<T>(BuildContext context, {required WidgetBuilder builder}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: AppColors.scrim,
    transitionDuration: nxMotion(context, 240),
    // The popup is its own route with no Scaffold, so it has to keep clear of the keyboard itself:
    // it is centered in the room above it, and scrolls when that room is too small.
    pageBuilder: (ctx, _, __) => Builder(
      builder: (media) {
        final keyboard = MediaQuery.viewInsetsOf(media).bottom;
        return Padding(
          padding: EdgeInsets.only(bottom: keyboard),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 24, vertical: keyboard > 0 ? 8 : 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  // Liquid glass over the dimmed page. The Material is transparent: it is only here
                  // so the rows inside can show their ink splash.
                  child: NxGlass(
                    radius: AppRadius.sheet,
                    blur: 22,
                    lifted: true,
                    child: Material(
                      color: Colors.transparent,
                      child: SingleChildScrollView(child: builder(ctx)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
    transitionBuilder: (ctx, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(scale: Tween<double>(begin: 0.94, end: 1).animate(curved), child: child),
      );
    },
  );
}

/// Popup with radio rows. Returns the chosen value (or null if dismissed).
Future<T?> showChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required List<(String, T)> options,
  required T selected,
}) {
  return showNxPopup<T>(
    context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          child: Text(title, style: AppText.itemTitle),
        ),
        for (var i = 0; i < options.length; i++)
          NxRadioRow(
            label: options[i].$1,
            selected: options[i].$2 == selected,
            showDivider: i < options.length - 1,
            onTap: () => Navigator.of(ctx).pop(options[i].$2),
          ),
      ],
    ),
  );
}
