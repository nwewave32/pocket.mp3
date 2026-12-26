import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:pocket_mp3/app/theme_setting.dart';
import 'package:pocket_mp3/design/design_preview.dart';
import 'package:pocket_mp3/library/mp3_library.dart';

import 'fake_audio_engine.dart';
import 'test_helpers.dart';

/// About › Theme: automatic, light or dark, kept across launches.
void main() {
  test('the choice is back after a relaunch; at first it follows the device', () async {
    final first = ThemeSetting();
    await first.load();
    expect(first.value, ThemeMode.system);
    await first.choose(ThemeMode.dark);

    final again = ThemeSetting();
    await again.load();
    expect(again.value, ThemeMode.dark);
  });

  test('a choice made while loading wins, and an unknown value is ignored', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({'theme.mode': 'dark'});
    final theme = ThemeSetting();
    final loading = theme.load();
    await theme.choose(ThemeMode.light);
    await loading;
    expect(theme.value, ThemeMode.light);

    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({'theme.mode': 'sepia'});
    final unknown = ThemeSetting();
    await unknown.load();
    expect(unknown.value, ThemeMode.system);
  });

  testWidgets('switching in About recolors the app at once', (tester) async {
    phone(tester);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    final empty = await tempRoot(tester, 'theme_test');
    await withRealIo(
      tester,
      () => tester.pumpWidget(DesignPreviewApp(
        library: Mp3Library(directory: () async => empty, picker: () async => const []),
        engine: FakeAudioEngine(),
      )),
    );
    await tester.tap(find.bySemanticsLabel('About'));
    await tester.pumpAndSettle();
    Brightness shown() => Theme.of(tester.element(find.text('ABOUT'))).brightness;
    Future<void> choose(String label) async {
      await tester.tap(find.bySemanticsLabel('Theme $label'));
      await tester.pumpAndSettle();
    }

    expect(shown(), Brightness.light);
    await choose('dark');
    expect(shown(), Brightness.dark);
    await choose('light');
    expect(shown(), Brightness.light);

    // Automatic follows the device again.
    await choose('automatic');
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(shown(), Brightness.dark);
  });
}
