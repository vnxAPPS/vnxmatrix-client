import 'dart:async';
import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/manager/android_manager.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/views/home/ended.dart';
import 'package:fl_clash/views/home/home.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_paths.dart';
import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

/// Records the runs the connect button asks for instead of starting a core.
class _RecordingSetup extends SetupAction {
  final runs = <bool>[];

  @override
  Future<bool> setRunning(bool running, {bool initialize = false}) async {
    runs.add(running);
    ref.read(runTimeProvider.notifier).value = running ? 1 : null;
    return true;
  }
}

class _RecordingProfilesAction extends ProfilesAction {
  final updated = <int>[];

  @override
  Future<void> updateProfile(
    Profile profile, {
    bool showLoading = false,
  }) async {
    updated.add(profile.id);
  }
}

Profile _profile({
  ProfileType type = ProfileType.url,
  SubscriptionInfo? info,
}) => Profile(
  id: 1,
  type: type,
  url: type == ProfileType.url ? 'https://sub.example.com/token' : '',
  label: 'vnxMATRIX',
  autoUpdateDuration: Duration.zero,
  subscriptionInfo: info,
);

SubscriptionInfo _info({
  Duration left = const Duration(days: 20),
  int used = 3,
}) => SubscriptionInfo(
  download: used << 30,
  total: 10 << 30,
  expire: DateTime.now().add(left).millisecondsSinceEpoch ~/ 1000,
);

void main() {
  late ProviderContainer container;
  late _RecordingSetup setup;
  late _RecordingProfilesAction profilesAction;

  setUpAll(() async {
    final home = Directory.systemTemp.createTempSync('home_dialogs_test');
    addTearDown(() => home.deleteSync(recursive: true));
    await useAppPaths(home);
  });

  void setUp_(List<Profile> profiles) {
    setup = _RecordingSetup();
    profilesAction = _RecordingProfilesAction();
    container = ProviderContainer(
      overrides: [
        initProvider.overrideWithBuild((_, _) => true),
        profilesProvider.overrideWith(() => TestProfiles(profiles)),
        profilesActionProvider.overrideWith(() => profilesAction),
        setupActionProvider.overrideWith(() => setup),
        suspendProvider.overrideWithValue(false),
        viewSizeProvider.overrideWithBuild((_, _) => const Size(400, 860)),
      ],
    );
    globalState.container = container;
    addTearDown(container.dispose);
    container.listen(currentProfileIdProvider, (_, _) {});
    container.read(currentProfileIdProvider.notifier).value =
        profiles.firstOrNull?.id;
    container.read(setupActionProvider.notifier);
  }

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    ThemeMode themeMode = ThemeMode.dark,
    bool brand = true,
  }) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: BrandSurfaces(
          enabled: brand,
          child: TestApp(
            locale: const Locale('en'),
            // Both themes, or a dark mode would quietly stay light.
            theme: ThemeData(brightness: Brightness.light),
            darkTheme: ThemeData(brightness: Brightness.dark),
            themeMode: themeMode,
            withStatusManager: true,
            child: child,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // The lit button glows without end, so a connected home never settles.
  Future<void> settleLit(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Color? fillOf(WidgetTester tester, String label) => tester
      .widget<Material>(
        find
            .descendant(
              of: find.widgetWithText(TextButton, label),
              matching: find.byType(Material),
            )
            .first,
      )
      .color;

  TextStyle? styleOf(WidgetTester tester, String text) =>
      tester.renderObject<RenderParagraph>(find.text(text)).text.style;

  group('alerts in the brand look', () {
    for (final (mode, accent) in [
      (ThemeMode.dark, BrandColors.neon),
      (ThemeMode.light, BrandColors.matrixOnLight),
    ]) {
      testWidgets('an opaque card, Manrope, the default action in the '
          'accent (${mode.name})', (tester) async {
        setUp_([_profile(info: _info())]);
        await pump(tester, const SizedBox(), themeMode: mode);

        unawaited(
          dialogs.showMessage(
            title: 'Title',
            message: const TextSpan(text: 'Body'),
          ),
        );
        await tester.pumpAndSettle();

        final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
        expect(dialog.backgroundColor, isNot(Colors.transparent));
        if (mode == ThemeMode.dark) {
          expect(dialog.backgroundColor, BrandColors.surface);
        }
        expect(dialog.shape, isA<RoundedSuperellipseBorder>());
        expect(styleOf(tester, 'Title')?.fontFamily, FontFamily.manrope.value);
        expect(fillOf(tester, 'Confirm'), accent);
        expect(fillOf(tester, 'Cancel'), isNot(accent));
      });
    }

    testWidgets('a destructive action stays red on the plain fill', (
      tester,
    ) async {
      setUp_([_profile(info: _info())]);
      await pump(tester, const SizedBox());

      unawaited(
        dialogs.showMessage(
          title: 'Delete?',
          message: const TextSpan(text: 'Body'),
          confirmText: 'Delete',
          destructive: true,
        ),
      );
      await tester.pumpAndSettle();

      final colorScheme = Theme.of(
        tester.element(find.text('Delete')),
      ).colorScheme;
      expect(styleOf(tester, 'Delete')?.color, colorScheme.destructive);
      expect(fillOf(tester, 'Delete'), fillOf(tester, 'Cancel'));
    });

    testWidgets('without the brand the alert keeps its own look', (
      tester,
    ) async {
      setUp_([_profile(info: _info())]);
      await pump(tester, const SizedBox(), brand: false);

      unawaited(
        dialogs.showMessage(
          title: 'Title',
          message: const TextSpan(text: 'Body'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        styleOf(tester, 'Title')?.fontFamily,
        isNot(FontFamily.manrope.value),
      );
      expect(fillOf(tester, 'Confirm'), isNot(BrandColors.neon));
    });

    testWidgets('a message is acknowledged with OK, not confirmed', (
      tester,
    ) async {
      setUp_([_profile(info: _info())]);
      await pump(tester, const SizedBox());

      unawaited(
        dialogs.showAlert(
          title: 'Add a key',
          message: const TextSpan(text: "Couldn't connect"),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.widgetWithText(TextButton, 'OK'), findsOneWidget);
      expect(find.text('Confirm'), findsNothing);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });
  });

  group('notices in the brand look', () {
    testWidgets('each level has its glyph and colour on the opaque card', (
      tester,
    ) async {
      setUp_([_profile(info: _info())]);
      await pump(tester, const SizedBox());

      // A phone shows two at a time.
      dialogs.showNotifier('Done', level: MessageLevel.success);
      dialogs.showNotifier('Failed', level: MessageLevel.error);
      await tester.pump(const Duration(milliseconds: 600));

      Material cardOf(String text) => tester.widget<Material>(
        find
            .ancestor(of: find.text(text), matching: find.byType(Material))
            .first,
      );
      for (final text in ['Done', 'Failed']) {
        expect(cardOf(text).color, BrandColors.surface, reason: text);
        expect(styleOf(tester, text)?.fontFamily, FontFamily.manrope.value);
      }
      GlyphIcon glyphBeside(String text) => tester.widget<GlyphIcon>(
        find.descendant(
          of: find
              .ancestor(of: find.text(text), matching: find.byType(Row))
              .first,
          matching: find.byType(GlyphIcon),
        ),
      );
      expect(glyphBeside('Done').color, BrandColors.neon);
      final error = Theme.of(
        tester.element(find.text('Failed')),
      ).colorScheme.error;
      expect(glyphBeside('Failed').color, error);

      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
    });
  });

  group('an ended subscription', () {
    test('knows what ended', () {
      final now = DateTime(2027, 1, 10);
      Profile withInfo(SubscriptionInfo? info) => _profile(info: info);
      SubscriptionInfo info({required DateTime expire, int used = 3}) =>
          SubscriptionInfo(
            download: used << 30,
            total: 10 << 30,
            expire: expire.millisecondsSinceEpoch ~/ 1000,
          );

      expect(subscriptionEndOf(null, now: now), isNull);
      expect(subscriptionEndOf(withInfo(null), now: now), isNull);
      expect(
        subscriptionEndOf(withInfo(info(expire: DateTime(2027, 2))), now: now),
        isNull,
      );
      expect(
        subscriptionEndOf(withInfo(info(expire: DateTime(2027))), now: now),
        SubscriptionEnd.expired,
      );
      expect(
        subscriptionEndOf(
          withInfo(info(expire: DateTime(2027, 2), used: 10)),
          now: now,
        ),
        SubscriptionEnd.traffic,
      );
      // No term and no traffic limit: it never ends.
      expect(
        subscriptionEndOf(withInfo(const SubscriptionInfo()), now: now),
        isNull,
      );
      // Only a panel's subscription has a term.
      expect(
        subscriptionEndOf(
          _profile(
            type: ProfileType.file,
            info: info(expire: DateTime(2027)),
          ),
          now: now,
        ),
        isNull,
      );
    });

    testWidgets('a live one connects at once', (tester) async {
      setUp_([_profile(info: _info())]);
      await pump(tester, const VnxHomeView());

      await tester.tap(find.byKey(const Key('neon-connect')));
      await settleLit(tester);

      expect(find.byKey(const Key('subscription-ended-dialog')), findsNothing);
      expect(setup.runs, [true]);
    });

    testWidgets('the card says it ended', (tester) async {
      setUp_([_profile(info: _info(left: const Duration(days: -2)))]);
      await pump(tester, const VnxHomeView());

      expect(
        tester.widget<Text>(find.byKey(const Key('subscription-days-1'))).data,
        'Ended',
      );
    });

    testWidgets('asks before it connects, and connects anyway on a tap', (
      tester,
    ) async {
      setUp_([_profile(info: _info(left: const Duration(days: -2)))]);
      await pump(tester, const VnxHomeView());

      await tester.tap(find.byKey(const Key('neon-connect')));
      await tester.pumpAndSettle();

      expect(find.text('Subscription ended'), findsOneWidget);
      expect(setup.runs, isEmpty);
      await tester.tap(find.byKey(const Key('subscription-ended-connect')));
      await settleLit(tester);

      expect(find.byKey(const Key('subscription-ended-dialog')), findsNothing);
      expect(setup.runs, [true]);
    });

    testWidgets('used traffic is told as such', (tester) async {
      setUp_([_profile(info: _info(used: 10))]);
      await pump(tester, const VnxHomeView());

      await tester.tap(find.byKey(const Key('neon-connect')));
      await tester.pumpAndSettle();

      expect(find.text('Traffic used up'), findsOneWidget);
    });

    testWidgets('refreshes the key without connecting', (tester) async {
      setUp_([_profile(info: _info(left: const Duration(days: -2)))]);
      await pump(tester, const VnxHomeView());

      await tester.tap(find.byKey(const Key('neon-connect')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('subscription-ended-sync')));
      await tester.pumpAndSettle();

      expect(profilesAction.updated, [1]);
      expect(setup.runs, isEmpty);
      expect(find.text('Key refreshed'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
    });

    testWidgets('renews in Telegram without connecting', (tester) async {
      setUp_([_profile(info: _info(left: const Duration(days: -2)))]);
      var renewed = 0;
      await pump(
        tester,
        Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () => toggleRunningOrExplainEnded(
              context,
              ref,
              renew: () async => renewed++,
            ),
            child: const Text('Go'),
          ),
        ),
      );

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('subscription-ended-renew')));
      await tester.pumpAndSettle();

      expect(renewed, 1);
      expect(setup.runs, isEmpty);
    });

    testWidgets('a tap beside the alert does nothing', (tester) async {
      setUp_([_profile(info: _info(left: const Duration(days: -2)))]);
      await pump(tester, const VnxHomeView());

      await tester.tap(find.byKey(const Key('neon-connect')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('subscription-ended-dialog')), findsNothing);
      expect(setup.runs, isEmpty);
    });

    testWidgets('turning off never asks', (tester) async {
      setUp_([_profile(info: _info(left: const Duration(days: -2)))]);
      await pump(tester, const VnxHomeView());
      container.read(runTimeProvider.notifier).value = 1;
      await settleLit(tester);

      await tester.tap(find.byKey(const Key('neon-connect')));
      await settleLit(tester);

      expect(find.byKey(const Key('subscription-ended-dialog')), findsNothing);
      expect(setup.runs, [false]);
    });
  });

  group('a refused vpn request', () {
    testWidgets('explains why and asks again on Allow', (tester) async {
      setUp_([_profile(info: _info())]);
      await pump(tester, const SizedBox());
      var retried = 0;

      final explained = explainVpnRefusal(
        VpnRefusal.cancelled,
        retry: () async => retried++,
      );
      await tester.pumpAndSettle();

      expect(find.text('Allow the VPN'), findsOneWidget);
      expect(find.textContaining(appName), findsOneWidget);
      await tester.tap(find.text('Allow'));
      await tester.pumpAndSettle();
      await explained;

      expect(retried, 1);
      expect(find.text('Allow the VPN'), findsNothing);
    });

    testWidgets('Not now leaves it off', (tester) async {
      setUp_([_profile(info: _info())]);
      await pump(tester, const SizedBox());
      var retried = 0;

      final explained = explainVpnRefusal(
        VpnRefusal.cancelled,
        retry: () async => retried++,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      await explained;

      expect(retried, 0);
    });

    testWidgets('Allow starts the vpn again by default', (tester) async {
      setUp_([_profile(info: _info())]);
      await pump(tester, const SizedBox());

      final explained = explainVpnRefusal(VpnRefusal.cancelled);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Allow'));
      await tester.pumpAndSettle();
      await explained;

      expect(setup.runs, [true]);
    });
  });
}
