import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/core/theme/app_colors.dart';
import 'package:nexbyte/core/theme/app_theme.dart';

/// WCAG contrast ratio between two opaque colors (1 = identical, 21 = black on white).
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  tearDown(() => AppColors.use(Brightness.dark));

  for (final p in [AppPalette.dark, AppPalette.light]) {
    final name = p.brightness.name;

    test('$name palette: text and accents stay readable', () {
      for (final surface in [p.bg, p.surface, p.field]) {
        expect(contrast(p.text, surface), greaterThanOrEqualTo(7), reason: 'text');
        expect(contrast(p.muted, surface), greaterThanOrEqualTo(4.5), reason: 'muted');
        expect(contrast(p.lime, surface), greaterThanOrEqualTo(4.5), reason: 'lime');
        expect(contrast(p.error, surface), greaterThanOrEqualTo(4.5), reason: 'error');
        expect(contrast(p.warn, surface), greaterThanOrEqualTo(4.5), reason: 'warn');
      }
      expect(contrast(p.onLime, p.lime), greaterThanOrEqualTo(4.5), reason: 'text on a lime button');
      expect(contrast(p.onSuccess, p.success), greaterThanOrEqualTo(4.5), reason: 'mark on the green');
      for (final surface in [p.bg, p.surface]) {
        expect(contrast(p.success, surface), greaterThanOrEqualTo(3), reason: 'green against its background');
      }
    });

    test('$name palette: lists have the sizes the painters expect', () {
      expect(p.glassEdge, hasLength(4)); // matches the 4 gradient stops in NxGlass
      expect(p.glow, hasLength(4)); // the 4 glows of NxBackdrop
    });
  }

  test('AppColors follows the palette that was switched on', () {
    AppColors.use(Brightness.light);
    expect(AppColors.brightness, Brightness.light);
    expect(AppColors.bg, AppPalette.light.bg);
    expect(AppColors.lime, AppPalette.light.lime);

    AppColors.use(Brightness.dark);
    expect(AppColors.brightness, Brightness.dark);
    expect(AppColors.bg, AppPalette.dark.bg);
  });

  test('buildTheme gives a light and a dark ThemeData with the accent as primary', () {
    final light = buildTheme(AppPalette.light);
    final dark = buildTheme(AppPalette.dark);
    expect(light.brightness, Brightness.light);
    expect(dark.brightness, Brightness.dark);
    expect(light.colorScheme.primary, AppPalette.light.lime);
    expect(dark.colorScheme.primary, AppPalette.dark.lime);
  });
}
