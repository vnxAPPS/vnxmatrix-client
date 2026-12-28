import 'dart:io';

import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/home/home.dart';
import 'package:fl_clash/views/home/neon_button.dart';
import 'package:fl_clash/views/home/subscription.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_paths.dart';
import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

const _link = 'https://sub.example.com/secret-token';

/// Records what the page asks of the profiles instead of going to the network
/// or the core.
class _RecordingProfilesAction extends ProfilesAction {
  final updated = <int>[];
  final deleted = <int>[];

  @override
  Future<void> updateProfile(
    Profile profile, {
    bool showLoading = false,
  }) async {
    updated.add(profile.id);
  }

  @override
  Future<List<Profile>> providerUsers(Profile profile) async => const [];

  @override
  Future<void> deleteProfile(int id) async {
    deleted.add(id);
    await ref.read(profilesProvider.notifier).del(id);
  }
}

Profile _profile({
  int id = 1,
  ProfileType type = ProfileType.url,
  SubscriptionInfo? info,
  Map<String, String> headers = const {},
}) => Profile(
  id: id,
  type: type,
  url: type == ProfileType.url ? _link : '',
  label: 'vnxMATRIX',
  lastUpdateDate: DateTime.now().subtract(const Duration(minutes: 5)),
  autoUpdateDuration: Duration.zero,
  subscriptionInfo: info,
  providerHeaders: headers,
);

SubscriptionInfo _info({required Duration left, int usedGb = 3}) =>
    SubscriptionInfo(
      upload: 1 << 30,
      download: (usedGb - 1) << 30,
      total: 10 << 30,
      expire: DateTime.now().add(left).millisecondsSinceEpoch ~/ 1000,
    );

void main() {
  late ProviderContainer container;
  late _RecordingProfilesAction action;

  setUpAll(() async {
    final home = Directory.systemTemp.createTempSync('home_subscription_test');
    addTearDown(() => home.deleteSync(recursive: true));
    await useAppPaths(home);
  });

  void setUp_(List<Profile> profiles, {bool simple = false}) {
    action = _RecordingProfilesAction();
    container = ProviderContainer(
      overrides: [
        initProvider.overrideWithBuild((_, _) => true),
        profilesProvider.overrideWith(() => TestProfiles(profiles)),
        profilesActionProvider.overrideWith(() => action),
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
          withStatusManager: true,
          child: child,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> scrollTo(WidgetTester tester, Key key) async {
    await tester.scrollUntilVisible(
      find.byKey(key),
      200,
      scrollable: find.descendant(
        of: find.byKey(const Key('vnx-subscription')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
  }

  String headline(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('subscription-headline'))).data!;

  testWidgets('the card on the home opens the page, by its link or a long '
      'press', (tester) async {
    setUp_([_profile(info: _info(left: const Duration(days: 20, hours: 2)))]);
    await pump(tester, const VnxHomeView());

    await tester.tap(find.byKey(const Key('subscription-details-1')));
    await tester.pumpAndSettle();
    expect(find.byType(VnxSubscriptionView), findsOneWidget);
    await tester.tap(find.byKey(const Key('subscription-back')));
    await tester.pumpAndSettle();
    expect(find.byType(VnxSubscriptionView), findsNothing);

    await tester.longPress(find.byKey(const Key('subscription-1')));
    await tester.pumpAndSettle();
    expect(find.byType(VnxSubscriptionView), findsOneWidget);
  });

  testWidgets('days left, the end date and the traffic are on top', (
    tester,
  ) async {
    setUp_([_profile(info: _info(left: const Duration(days: 20, hours: 2)))]);
    await pump(tester, const VnxSubscriptionView(profileId: 1));
    expect(find.text('vnxMATRIX'), findsOneWidget);
    expect(headline(tester), '20 days');
    expect(find.textContaining('until '), findsOneWidget);
    final traffic = tester
        .widget<Text>(find.byKey(const Key('subscription-traffic')))
        .data!;
    expect(traffic, contains(' of '));
    expect(find.byKey(const Key('subscription-renew')), findsOneWidget);
  });

  testWidgets('three days or less turn amber', (tester) async {
    setUp_([_profile(info: _info(left: const Duration(days: 2, hours: 2)))]);
    await pump(tester, const VnxSubscriptionView(profileId: 1));
    expect(headline(tester), '2 days');
    final text = tester.widget<Text>(
      find.byKey(const Key('subscription-headline')),
    );
    expect(text.style!.color, NeonConnectButton.amber);
  });

  testWidgets('an ended subscription says so and points to renewal', (
    tester,
  ) async {
    setUp_([_profile(info: _info(left: const Duration(days: -1)))]);
    await pump(tester, const VnxSubscriptionView(profileId: 1));
    expect(headline(tester), 'Ended');
    expect(
      find.text('Renew it in Telegram and the key works again'),
      findsOneWidget,
    );
  });

  testWidgets('the link is never printed, not even to a screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    setUp_([_profile(info: _info(left: const Duration(days: 20)))]);
    await pump(tester, const VnxSubscriptionView(profileId: 1));
    expect(find.textContaining('secret-token'), findsNothing);

    await tester.tap(find.byKey(const Key('subscription-qr')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('subscription-qr-code')), findsOneWidget);
    expect(find.textContaining('secret-token'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('secret-token')), findsNothing);
    semantics.dispose();
  });

  testWidgets('copy puts the link on the clipboard', (tester) async {
    final copied = <String?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String?);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    setUp_([_profile(info: _info(left: const Duration(days: 20)))]);
    await pump(tester, const VnxSubscriptionView(profileId: 1));
    await tester.tap(find.byKey(const Key('subscription-copy')));
    await tester.pumpAndSettle();
    expect(copied, [_link]);
  });

  testWidgets('refresh updates this subscription', (tester) async {
    setUp_([_profile(info: _info(left: const Duration(days: 20)))]);
    await pump(tester, const VnxSubscriptionView(profileId: 1));
    await tester.tap(find.byKey(const Key('subscription-sync')));
    await tester.pumpAndSettle();
    expect(action.updated, [1]);
    expect(find.text('Key refreshed'), findsOneWidget);
    // The notice goes on its own.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('delete asks first, then goes back to the home', (tester) async {
    setUp_([_profile(info: _info(left: const Duration(days: 20)))]);
    await pump(tester, const VnxHomeView());
    await tester.tap(find.byKey(const Key('subscription-details-1')));
    await tester.pumpAndSettle();
    await scrollTo(tester, const Key('subscription-delete'));
    await tester.tap(find.byKey(const Key('subscription-delete')));
    await tester.pumpAndSettle();
    expect(action.deleted, isEmpty);

    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(action.deleted, [1]);
    expect(find.byType(VnxSubscriptionView), findsNothing);
    expect(container.read(profilesProvider), isEmpty);
  });

  testWidgets('a file has no renewal, refresh, QR or link', (tester) async {
    setUp_([_profile(type: ProfileType.file)]);
    await pump(tester, const VnxSubscriptionView(profileId: 1));
    for (final key in [
      'subscription-renew',
      'subscription-sync',
      'subscription-qr',
      'subscription-copy',
      'subscription-headline',
    ]) {
      expect(find.byKey(Key(key)), findsNothing, reason: key);
    }
    expect(find.byKey(const Key('subscription-rename')), findsOneWidget);
  });

  testWidgets('the panel\'s support page shows when it sends one', (
    tester,
  ) async {
    setUp_([
      _profile(
        info: _info(left: const Duration(days: 20)),
        headers: const {'support-url': 'https://t.me/vnx_support'},
      ),
    ]);
    await pump(tester, const VnxSubscriptionView(profileId: 1));
    await scrollTo(tester, const Key('subscription-support'));
    expect(find.byKey(const Key('subscription-support')), findsOneWidget);
    expect(find.byKey(const Key('subscription-web-page')), findsNothing);
  });

  testWidgets('experienced rows are folded, and gone in simple mode', (
    tester,
  ) async {
    setUp_([_profile(info: _info(left: const Duration(days: 20)))]);
    await pump(tester, const VnxSubscriptionView(profileId: 1));
    await scrollTo(tester, const Key('subscription-experienced'));
    expect(find.byKey(const Key('subscription-edit')), findsNothing);
    await tester.tap(find.byKey(const Key('subscription-experienced')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('subscription-edit')), findsOneWidget);
    expect(find.byKey(const Key('subscription-config')), findsOneWidget);
  });

  testWidgets('simple mode has no experienced rows', (tester) async {
    setUp_([
      _profile(info: _info(left: const Duration(days: 20)), id: 1),
    ], simple: true);
    await pump(tester, const VnxSubscriptionView(profileId: 1));
    expect(find.byKey(const Key('subscription-experienced')), findsNothing);
  });

  for (final locale in ['en', 'ru']) {
    for (final mode in [ThemeMode.dark, ThemeMode.light]) {
      testWidgets('fits 320×640 in $locale, ${mode.name}', (tester) async {
        setUp_([
          _profile(info: _info(left: const Duration(days: 2, hours: 3))),
        ]);
        await pump(
          tester,
          const VnxSubscriptionView(profileId: 1),
          size: const Size(320, 640),
          locale: locale,
          themeMode: mode,
        );
        expect(tester.takeException(), isNull);
        await scrollTo(tester, const Key('subscription-delete'));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
