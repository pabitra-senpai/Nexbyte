import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';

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
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surfaceNav,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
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
                        color: const Color(0x26C6FF3D),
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

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.selected, required this.onTap});

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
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
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: selected ? AppColors.lime : AppColors.muted),
            duration: const Duration(milliseconds: 220),
            builder: (context, color, _) => Column(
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
                      child: Icon(icon, size: 22, color: color),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(label, style: AppText.nav.copyWith(color: color)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
