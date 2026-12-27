import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/views/home/add_key.dart';
import 'package:fl_clash/views/home/welcome.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_paths.dart';
import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

class _RecordingProfilesAction extends ProfilesAction {
  final links = <String>[];
  final pageChoices = <bool>[];

  @override
  Future<Profile?> addProfileFromLink(
    String link, {
    String? label,
    String ageSecretKey = '',
    bool sendDeviceHeaders = true,
    bool showProfiles = true,
  }) async {
    links.add(link);
    pageChoices.add(showProfiles);
    return null;
  }
}

void main() {
  late ProviderContainer container;
  late _RecordingProfilesAction action;

  setUpAll(() async {
    final home = Directory.systemTemp.createTempSync('home_add_key_test');
    addTearDown(() => home.deleteSync(recursive: true));
    await useAppPaths(home);
  });

  void setUp_({bool simple = false}) {
    action = _RecordingProfilesAction();
    container = ProviderContainer(
      overrides: [
        profilesProvider.overrideWith(() => TestProfiles(const [])),
        profilesActionProvider.overrideWith(() => action),
        if (simple) simpleModeProvider.overrideWithValue(true),
        viewSizeProvider.overrideWithBuild((_, _) => const Size(400, 860)),
      ],
    );
    globalState.container = container;
    addTearDown(container.dispose);
  }

  void mockClipboard(WidgetTester tester, String? text) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async =>
          call.method == 'Clipboard.getData' ? {'text': text} : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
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
          child: Scaffold(body: Center(child: child)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Widget opener() => Consumer(
    builder: (context, ref, _) => FilledButton(
      onPressed: () => showAddKeySheet(context, ref),
      child: const Text('open'),
    ),
  );

  Future<void> openSheet(
    WidgetTester tester, {
    Size size = const Size(400, 860),
    String locale = 'en',
    ThemeMode themeMode = ThemeMode.dark,
  }) async {
    await pump(
      tester,
      opener(),
      size: size,
      locale: locale,
      themeMode: themeMode,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  IconButton submit(WidgetTester tester) =>
      tester.widget<IconButton>(find.byKey(const Key('add-key-submit')));

  testWidgets('offers paste, a link field, QR, a file and the bot', (
    tester,
  ) async {
    setUp_();
    await openSheet(tester);
    expect(find.byType(AddKeySheet), findsOneWidget);
    for (final key in [
      'add-key-paste',
      'add-key-field',
      'add-key-scan',
      'add-key-file',
      'add-key-custom',
      'add-key-telegram',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    expect(find.text('@vnxMATRIX_Gateway_bot'), findsOneWidget);
    expect(find.byKey(const Key('add-key-phone')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the simple mode leaves out the custom profile', (tester) async {
    setUp_(simple: true);
    await openSheet(tester);
    expect(find.byKey(const Key('add-key-custom')), findsNothing);
    expect(find.byKey(const Key('add-key-scan')), findsOneWidget);
  });

  testWidgets('the key on the clipboard is added in one tap', (tester) async {
    setUp_();
    mockClipboard(tester, ' https://example.com/sub ');
    await openSheet(tester);
    await tester.tap(find.byKey(const Key('add-key-paste')));
    await tester.pumpAndSettle();
    expect(action.links, ['https://example.com/sub']);
    expect(action.pageChoices, [false]);
    expect(find.byType(AddKeySheet), findsNothing);
  });

  testWidgets('a clipboard without a key says so and stays open', (
    tester,
  ) async {
    setUp_();
    mockClipboard(tester, 'hello');
    await openSheet(tester);
    await tester.tap(find.byKey(const Key('add-key-paste')));
    await tester.pumpAndSettle();
    expect(find.text(currentAppLocalizations.invalidLinkTip), findsOneWidget);
    expect(find.byType(AddKeySheet), findsOneWidget);
    expect(action.links, isEmpty);
  });

  testWidgets('a typed link is added once there is one', (tester) async {
    setUp_();
    await openSheet(tester);
    expect(submit(tester).onPressed, isNull);
    await tester.enterText(
      find.byKey(const Key('add-key-field')),
      ' vless://id@example.com:443#NL ',
    );
    await tester.pump();
    expect(submit(tester).onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('add-key-submit')));
    await tester.pumpAndSettle();
    expect(action.links, ['vless://id@example.com:443#NL']);
    expect(find.byType(AddKeySheet), findsNothing);
  });

  testWidgets('what is not a key is refused and the sheet stays', (
    tester,
  ) async {
    setUp_();
    await openSheet(tester);
    await tester.enterText(
      find.byKey(const Key('add-key-field')),
      'wireguard://key@example.com:51820',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text(currentAppLocalizations.invalidLinkTip), findsOneWidget);
    expect(find.byType(AddKeySheet), findsOneWidget);
    expect(action.links, isEmpty);
    // Typing again clears the complaint.
    await tester.enterText(find.byKey(const Key('add-key-field')), 'https://');
    await tester.pump();
    expect(find.text(currentAppLocalizations.invalidLinkTip), findsNothing);
  });

  testWidgets('dismissing the sheet adds nothing', (tester) async {
    setUp_();
    await openSheet(tester);
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    expect(find.byType(AddKeySheet), findsNothing);
    expect(action.links, isEmpty);
  });

  testWidgets('a theme switched while the sheet is open repaints it', (
    tester,
  ) async {
    setUp_();
    await openSheet(tester, themeMode: ThemeMode.light);
    Color? sheetColor() =>
        tester.widget<Material>(find.byKey(const Key('home-sheet'))).color;
    expect(sheetColor(), isNot(BrandColors.voidBlack));

    await pump(tester, opener(), themeMode: ThemeMode.dark);
    expect(find.byType(AddKeySheet), findsOneWidget);
    expect(sheetColor(), BrandColors.voidBlack);
  });

  testWidgets('"I have a key" on the welcome opens the sheet', (tester) async {
    setUp_();
    await pump(
      tester,
      const SingleChildScrollView(child: VnxWelcome()),
      size: const Size(400, 900),
    );
    await tester.tap(find.byKey(const Key('welcome-have-key')));
    await tester.pumpAndSettle();
    expect(find.byType(AddKeySheet), findsOneWidget);
  });

  for (final locale in ['en', 'ru']) {
    for (final mode in [ThemeMode.dark, ThemeMode.light]) {
      testWidgets('fits a 320×640 phone ($locale, ${mode.name})', (
        tester,
      ) async {
        setUp_();
        mockClipboard(tester, 'hello');
        await openSheet(
          tester,
          size: const Size(320, 640),
          locale: locale,
          themeMode: mode,
        );
        expect(tester.takeException(), isNull);
        // With the complaint under the field too.
        await tester.tap(find.byKey(const Key('add-key-paste')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byKey(const Key('add-key-telegram')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('add-key-telegram')).hitTestable(),
          findsOneWidget,
        );
      });
    }
  }
}
