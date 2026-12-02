import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'nx_pressable.dart';

/// "Bare icon" empty state: a plain outline icon with nothing around it, a title, one line of
/// text and, when [actionLabel] and [onAction] are given, one small pill button (the same
/// accent as a selected chip).
///
/// The block sits in the middle of the room that is left on the screen. [aboveHeight] is the
/// height already used above it by the screen (title, search, chips), without the status bar;
/// the status bar and the navigation bar are taken from the screen padding.
class NxEmptyState extends StatelessWidget {
  const NxEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
    this.aboveHeight = 60,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final double aboveHeight;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final room = MediaQuery.sizeOf(context).height - pad.top - pad.bottom - aboveHeight;
    final hasAction = actionLabel != null && onAction != null;
    return ConstrainedBox(
      // At least 300 high, so a landscape phone still scrolls instead of squeezing the block.
      constraints: BoxConstraints(minHeight: math.max(300, room)),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: AppColors.muted),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppText.display,
                fontSize: 18,
                height: 1.3,
                letterSpacing: -0.2,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 6),
            Text(subtitle, style: AppText.metaSmall, textAlign: TextAlign.center),
            if (hasAction) ...[
              const SizedBox(height: 22),
              _EmptyAction(label: actionLabel!, onTap: onAction!),
            ],
          ],
        ),
      ),
    );
  }
}

/// The small white pill under the text. Looks like a selected chip, a little larger.
class _EmptyAction extends StatelessWidget {
  const _EmptyAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: NxPressable(
        child: Material(
          color: AppColors.lime,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              onTap();
            },
            child: ConstrainedBox(
              // minHeight, not height: a large system font makes the pill grow with the text.
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Center(
                  widthFactor: 1,
                  child: Text(label, style: AppText.chip.copyWith(fontSize: 14, color: AppColors.onLime)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
