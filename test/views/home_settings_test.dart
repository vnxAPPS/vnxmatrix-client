import 'dart:io';

import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/home/home.dart';
import 'package:fl_clash/views/home/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_paths.dart';
import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

Profile _profile(int id, String label) => Profile(
  id: id,
  type: ProfileType.url,
  url: 'https://sub.example.com/$id',
  label: label,
  autoUpdateDuration: Duration.zero,
);

void main() {
  late ProviderContainer container;

  setUpAll(() async {
    final home = Directory.systemTemp.createTempSync('home_settings_test');
    addTearDown(() => home.deleteSync(recursive: true));
    await useAppPaths(home);
  });

  void setUp_({bool simple = false, List<Profile> profiles = const []}) {
    container = ProviderContainer(
      overrides: [
        initProvider.overrideWithBuild((_, _) => true),
        profilesProvider.overrideWith(() => TestProfiles(profiles)),
        suspendProvider.overrideWithValue(false),
        if (simple) simpleModeProvider.overrideWithValue(true),
        viewSizeProvider.overrideWithBuild((_, _) => const Size(400, 860)),
      ],
    );
    globalState.container = container;
    addTearDown(container.dispose);
    container.listen(currentProfileIdProvider, (_, _) {});
    container.read(currentProfileIdProvider.notifier).value =
        profiles.firstOrNull?.id;
  }

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    Size size = const Size(400, 860),
    String locale = 'en',
    ThemeMode themeMode = ThemeMode.dark,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          locale: Locale(locale),
          // Both themes, or a dark mode would quietly stay light.
          theme: ThemeData(brightness: Brightness.light),
          darkTheme: ThemeData(brightness: Brightness.dark),
          themeMode: themeMode,
          child: child,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the gear on the home opens the new settings', (tester) async {
    setUp_(profiles: [_profile(1, 'vnxMATRIX')]);
    await pump(tester, const VnxHomeView());
    await tester.tap(find.byKey(const Key('home-settings')));
    await tester.pumpAndSettle();
    expect(find.byType(VnxSettingsView), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings-back')));
    await tester.pumpAndSettle();
    expect(find.byType(VnxSettingsView), findsNothing);
  });

  testWidgets('what a person needs is on top, the rest is folded', (
    tester,
  ) async {
    setUp_();
    await pump(tester, const VnxSettingsView());
    for (final key in [
      'settings-language',
      'settings-theme-system',
      'settings-theme-light',
      'settings-theme-dark',
      'settings-telegram',
      'settings-about',
      'settings-disclaimer',
      'settings-experienced',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    expect(find.text('@vnxMATRIX_Gateway_bot'), findsOneWidget);
    const folded = [
      'settings-general',
      'settings-advanced',
      'settings-resources',
      'settings-backup',
      'settings-theme-more',
    ];
    for (final key in folded) {
      expect(find.byKey(Key(key)), findsNothing, reason: '$key is folded');
    }

    await tester.tap(find.byKey(const Key('settings-experienced')));
    await tester.pumpAndSettle();
    for (final key in folded) {
      await tester.scrollUntilVisible(
        find.byKey(Key(key)),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }

    await tester.scrollUntilVisible(
      find.byKey(const Key('settings-experienced')),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('settings-experienced')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-advanced')), findsNothing);
  });

  testWidgets('the theme changes with one tap on the card', (tester) async {
    setUp_();
    await pump(tester, const VnxSettingsView());
    await tester.tap(find.byKey(const Key('settings-theme-light')));
    await tester.pumpAndSettle();
    expect(container.read(themeSettingProvider).themeMode, ThemeMode.light);
    await tester.tap(find.byKey(const Key('settings-theme-dark')));
    await tester.pumpAndSettle();
    expect(container.read(themeSettingProvider).themeMode, ThemeMode.dark);
    await tester.tap(find.byKey(const Key('settings-theme-system')));
    await tester.pumpAndSettle();
    expect(container.read(themeSettingProvider).themeMode, ThemeMode.system);
  });

  testWidgets('the language is picked in a sheet', (tester) async {
    setUp_();
    await pump(tester, const VnxSettingsView());
    await tester.tap(find.byKey(const Key('settings-language')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-language-ru')));
    await tester.pumpAndSettle();
    expect(container.read(appSettingProvider).locale, 'ru');

    await tester.tap(find.byKey(const Key('settings-language')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-language-default')));
    await tester.pumpAndSettle();
    expect(container.read(appSettingProvider).locale, isNull);
  });

  testWidgets('the simple mode keeps only the basics', (tester) async {
    setUp_(simple: true);
    await pump(tester, const VnxSettingsView());
    expect(find.byKey(const Key('settings-disclaimer')), findsNothing);
    await tester.tap(find.byKey(const Key('settings-experienced')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-general')), findsOneWidget);
    expect(find.byKey(const Key('settings-advanced')), findsNothing);
    expect(find.byKey(const Key('settings-backup')), findsNothing);
  });

  for (final locale in ['en', 'ru']) {
    for (final mode in [ThemeMode.dark, ThemeMode.light]) {
      testWidgets('fits a 320×640 phone ($locale, ${mode.name})', (
        tester,
      ) async {
        setUp_();
        await pump(
          tester,
          const VnxSettingsView(),
          size: const Size(320, 640),
          locale: locale,
          themeMode: mode,
        );
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(
          find.byKey(const Key('settings-experienced')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('settings-experienced')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
