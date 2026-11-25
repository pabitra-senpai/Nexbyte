import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/app.dart';
import 'package:nexbyte/core/theme/app_colors.dart';
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/features/home/home_screen.dart';
import 'package:nexbyte/features/onboarding/welcome_screen.dart';
import 'package:nexbyte/features/settings/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Color of the "SUPPORTED" label on Home. Home does not watch the theme, so it only gets
/// the new color if the app rebuilds everything after a theme change.
Color? supportedColor(WidgetTester tester) => tester.widget<Text>(find.text('SUPPORTED')).style?.color;

Future<ProviderContainer> start(WidgetTester tester, Map<String, Object> saved) async {
  kSupportedAutoScroll = false; // keep pumpAndSettle finite
  SharedPreferences.setMockInitialValues(saved);
  final prefs = await SharedPreferences.getInstance();
  firstRunAccepted.value = true; // go straight to Home

  tester.view.physicalSize = const Size(1200, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const NexbyteApp()));
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
  return container;
}

void main() {
  tearDown(() => AppColors.use(Brightness.dark));

  testWidgets('a saved light theme is used from the first frame', (tester) async {
    await start(tester, {'theme_mode': 'light'});
    expect(AppColors.brightness, Brightness.light);
    expect(supportedColor(tester), AppPalette.light.muted);
  });

  testWidgets('switching the theme in Settings repaints widgets that do not watch it', (tester) async {
    final container = await start(tester, {'theme_mode': 'dark'});
    expect(supportedColor(tester), AppPalette.dark.muted);

    container.read(settingsProvider.notifier).setThemeMode('light');
    await tester.pumpAndSettle();
    expect(AppColors.brightness, Brightness.light);
    expect(supportedColor(tester), AppPalette.light.muted);

    container.read(settingsProvider.notifier).setThemeMode('dark');
    await tester.pumpAndSettle();
    expect(supportedColor(tester), AppPalette.dark.muted);
  });

  testWidgets('"System" follows the phone and reacts when it changes', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await start(tester, {'theme_mode': 'system'});
    expect(AppColors.brightness, Brightness.light);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(AppColors.brightness, Brightness.dark);
    expect(supportedColor(tester), AppPalette.dark.muted);
  });

  test('an unknown saved theme falls back to dark', () async {
    SharedPreferences.setMockInitialValues({'theme_mode': 'purple'});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
    addTearDown(container.dispose);
    expect(container.read(settingsProvider).themeMode, 'dark');
  });
}
