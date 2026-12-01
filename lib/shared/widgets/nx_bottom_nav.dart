import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'nx_glass.dart';

class NxBottomNav extends StatelessWidget {
  const NxBottomNav({super.key, required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const _items = [
    (Icons.home_outlined, 'Home'),
    (Icons.arrow_circle_down_outlined, 'Downloads'),
    (Icons.play_arrow_outlined, 'Library'),
    (Icons.tune_outlined, 'Settings'),
  ];

  static const _pillWidth = 56.0;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
        child: NxGlass(
          radius: 26,
          blur: 20,
          lifted: true,
          shadowDy: -4, // the bar sits at the bottom, so its shadow falls upward onto the page
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 2),
          child: LayoutBuilder(
            builder: (context, box) {
              final itemWidth = box.maxWidth / _items.length;
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    top: 3,
                    left: currentIndex * itemWidth + (itemWidth - _pillWidth) / 2,
                    width: _pillWidth,
                    height: 30,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.lime,
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < _items.length; i++)
                        Expanded(
                          child: _NavItem(
                            icon: _items[i].$1,
                            label: _items[i].$2,
                            selected: i == currentIndex,
                            onTap: () {
                              if (i != currentIndex) HapticFeedback.selectionClick();
                              onTap(i);
                            },
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The same four tabs as a vertical bar on the left, for tablets and phones held sideways
/// (see [kRailBreakpoint]). Looks and sounds the same as [NxBottomNav] for a screen reader.
class NxSideNav extends StatelessWidget {
  const NxSideNav({super.key, required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const width = 88.0;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      right: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
        child: SizedBox(
          width: width,
          child: NxGlass(
            radius: 26,
            blur: 20,
            lifted: true,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: SingleChildScrollView(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < NxBottomNav._items.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        decoration: BoxDecoration(
                          color: i == currentIndex ? AppColors.lime : const Color(0x00000000),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: _NavItem(
                          icon: NxBottomNav._items[i].$1,
                          label: NxBottomNav._items[i].$2,
                          selected: i == currentIndex,
                          filled: true,
                          onTap: () {
                            if (i != currentIndex) HapticFeedback.selectionClick();
                            onTap(i);
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// true = the whole item sits on the lime pill (side bar), so its label is dark too.
  /// false = only the icon sits on the pill (bottom bar); the label below it stays lime.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final iconColor = selected ? AppColors.onLime : AppColors.muted;
    final labelColor = selected ? (filled ? AppColors.onLime : AppColors.lime) : AppColors.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: 30,
                child: Center(
                  child: AnimatedScale(
                    scale: selected ? 1.1 : 1.0,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutBack,
                    child: TweenAnimationBuilder<Color?>(
                      tween: ColorTween(end: iconColor),
                      duration: const Duration(milliseconds: 220),
                      builder: (context, color, _) => Icon(icon, size: 22, color: color),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              // The tab names are short single words in a fixed-width slot: with a very large
              // system font they would run into the next tab, so only these labels are capped.
              TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: labelColor),
                duration: const Duration(milliseconds: 220),
                builder: (context, color, _) => Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                  style: AppText.nav.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
