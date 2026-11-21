# Contributing

## Adding a new website (e.g. Instagram)

1. Open `lib/data/platforms/instagram_handler.dart` (or create a new `<site>_handler.dart`).
2. Implement `matches`, optionally `normalize`, `infoArgs`, `downloadArgs`, and set `enabled => true`.
3. Make sure the handler is listed in `lib/data/platforms/platform_registry.dart`.

That is all: the Home screen chips, link validation, the Format screen and downloads all
use the registry, so no UI changes are needed.

```dart
class ExampleHandler extends PlatformHandler {
  const ExampleHandler();
  @override String get id => 'example';
  @override String get displayName => 'Example';
  @override bool get enabled => true;
  @override bool matches(Uri uri) => uri.host.endsWith('example.com');
}
```

Add a unit test in `test/platform_test.dart` for the new `matches` / `normalize` logic.

## Rules
- `flutter analyze` and `flutter test` must pass.
- Keep user-visible text in plain, short English.
- Do not add analytics, ads or trackers.
- Do not add DRM or paywall circumvention.
