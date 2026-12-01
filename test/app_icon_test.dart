import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/features/settings/app_icon.dart';
import 'package:nexbyte/shared/widgets/nx_app_icon.dart';

/// Stand-in for the Kotlin side.
class _FakeIconChannel extends AppIconChannel {
  _FakeIconChannel({this.id = defaultAppIconId, this.allow = true});

  String id;
  bool allow;
  final calls = <String>[];

  @override
  Future<String> current() async => id;

  @override
  Future<bool> set(String newId) async {
    calls.add(newId);
    if (!allow) return false;
    id = newId;
    return true;
  }
}

void main() {
  test('there are six icons with unique ids and the default is one of them', () {
    expect(appIconChoices.length, 6);
    expect(appIconChoices.map((c) => c.id).toSet().length, 6);
    expect(appIconChoices.map((c) => c.id), contains(defaultAppIconId));
    expect(appIconById('nope').id, appIconChoices.first.id);
  });

  test('Dart ids, Kotlin aliases and the manifest list the same icons', () {
    final kotlin = File('android_overlay/app/src/main/kotlin/io/nexbyte/app/AppIcon.kt').readAsStringSync();
    final manifest = File('android_overlay/app/src/main/AndroidManifest.xml').readAsStringSync();
    final pairs = RegExp(r'"(\w+)" to "(\w+)"').allMatches(kotlin).map((m) => (m[1]!, m[2]!)).toList();

    expect(pairs.map((p) => p.$1).toList(), appIconChoices.map((c) => c.id).toList());
    for (final (id, alias) in pairs) {
      expect(manifest, contains('android:name=".$alias"'), reason: 'manifest has no alias $alias');
      expect(manifest, contains('@mipmap/ic_launcher_$id'), reason: 'manifest has no icon for $id');
    }
    // Only the default alias starts enabled.
    expect(RegExp('android:enabled="true"').allMatches(manifest).length, 1);
  });

  test('the icon shown follows what Android reports', () async {
    final fake = _FakeIconChannel(id: 'lime_arcs');
    final container = ProviderContainer(overrides: [appIconChannelProvider.overrideWithValue(fake)]);
    addTearDown(container.dispose);

    expect(container.read(appIconProvider), defaultAppIconId); // until Android answers
    await Future<void>.delayed(Duration.zero);
    expect(container.read(appIconProvider), 'lime_arcs');
  });

  test('selecting an icon switches it, and a refusal keeps the old one', () async {
    final fake = _FakeIconChannel();
    final container = ProviderContainer(overrides: [appIconChannelProvider.overrideWithValue(fake)]);
    addTearDown(container.dispose);
    container.read(appIconProvider);
    await Future<void>.delayed(Duration.zero);

    expect(await container.read(appIconProvider.notifier).select('black_tray'), isTrue);
    expect(container.read(appIconProvider), 'black_tray');
    expect(fake.calls, ['black_tray']);

    // Same icon again: nothing is sent.
    expect(await container.read(appIconProvider.notifier).select('black_tray'), isTrue);
    expect(fake.calls, ['black_tray']);

    fake.allow = false;
    expect(await container.read(appIconProvider.notifier).select('white_tray'), isFalse);
    expect(container.read(appIconProvider), 'black_tray');
  });

  testWidgets('every icon can be drawn', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Wrap(children: [for (final c in appIconChoices) NxAppIcon(choice: c, size: 64)]),
      ),
    );
    expect(find.byType(NxAppIcon), findsNWidgets(6));
    expect(tester.takeException(), isNull);
  });
}
