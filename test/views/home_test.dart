import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/home/home.dart';
import 'package:fl_clash/views/home/matrix_rain.dart';
import 'package:fl_clash/views/home/neon_button.dart';
import 'package:fl_clash/views/navigation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_paths.dart';
import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

class _RecordingSetupAction extends SetupAction {
  final requests = <bool>[];

  @override
  Future<bool> setRunning(bool running, {bool initialize = false}) {
    requests.add(running);
    ref.read(runTimeProvider.notifier).value = running ? 1 : null;
    return Future.value(true);
  }
}

Profile _profile(int id, String label, {SubscriptionInfo? info}) => Profile(
  id: id,
  type: ProfileType.url,
  url: 'https://sub.example.com/$id',
  label: label,
  autoUpdateDuration: Duration.zero,
  subscriptionInfo: info,
);

Group _group(String name, List<String> proxies, {String? now}) => Group(
  type: GroupType.Selector,
  name: name,
  hidden: false,
  now: now,
  all: [for (final proxy in proxies) Proxy(name: proxy, type: 'ss')],
);

void main() {
  late ProviderContainer container;
  late _RecordingSetupAction setup;

  setUpAll(() async {
    final home = Directory.systemTemp.createTempSync('home_test');
    addTearDown(() => home.deleteSync(recursive: true));
    await useAppPaths(home);
  });

  void setUp_({
    List<Profile> profiles = const [],
    List<Group> groups = const [],
  }) {
    container = ProviderContainer(
      overrides: [
        initProvider.overrideWithBuild((_, _) => true),
        profilesProvider.overrideWith(() => TestProfiles(profiles)),
        setupActionProvider.overrideWith(() => setup = _RecordingSetupAction()),
        suspendProvider.overrideWithValue(false),
        viewSizeProvider.overrideWithBuild((_, _) => const Size(400, 860)),
      ],
    );
    globalState.container = container;
    addTearDown(container.dispose);
    container.listen(currentProfileIdProvider, (_, _) {});
    container.read(currentProfileIdProvider.notifier).value =
        profiles.firstOrNull?.id;
    container.listen(groupsProvider, (_, _) {});
    container.read(groupsProvider.notifier).value = indexGroupMembers(groups);
    container.read(setupActionProvider.notifier);
  }

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    ThemeMode themeMode = ThemeMode.light,
  }) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          locale: const Locale('en'),
          themeMode: themeMode,
          child: child,
        ),
      ),
    );
    await tester.pump();
  }

  group('NeonConnectButton', () {
    testWidgets('a tap presses it; without a handler it does nothing', (
      tester,
    ) async {
      var taps = 0;
      Widget button(NeonState state, VoidCallback? onPressed) => TestApp(
        child: Scaffold(
          body: Center(
            child: NeonConnectButton(
              state: state,
              label: 'Start',
              onPressed: onPressed,
            ),
          ),
        ),
      );
      await tester.pumpWidget(button(NeonState.off, () => taps++));
      await tester.tap(find.byKey(const Key('neon-connect')));
      await tester.pump();
      expect(taps, 1);
      expect(find.bySemanticsLabel('Start'), findsOneWidget);

      // Lighting up and going amber animate without errors.
      await tester.pumpWidget(button(NeonState.on, () => taps++));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpWidget(button(NeonState.suspended, () => taps++));
      await tester.pump(const Duration(milliseconds: 800));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(button(NeonState.off, null));
      await tester.tap(find.byKey(const Key('neon-connect')));
      expect(taps, 1);
    });

    testWidgets('off shows the silver mark, on the neon one', (tester) async {
      Widget button(NeonState state) => TestApp(
        child: Scaffold(
          body: Center(
            child: NeonConnectButton(
              state: state,
              label: 'Start',
              onPressed: () {},
            ),
          ),
        ),
      );
      await tester.pumpWidget(button(NeonState.off));
      expect(find.byKey(const Key('neon-mark-silver')), findsOneWidget);
      expect(find.byKey(const Key('neon-mark-lit')), findsNothing);

      await tester.pumpWidget(button(NeonState.on));
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.byKey(const Key('neon-mark-lit')), findsOneWidget);
      expect(find.byKey(const Key('neon-mark-silver')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('VnxHomeView', () {
    testWidgets('one button connects, the subscription shows its servers', (
      tester,
    ) async {
      setUp_(
        profiles: [_profile(1, 'vnxMATRIX'), _profile(2, 'Backup')],
        groups: [
          _group('Servers', [
            '🇳🇱 Amsterdam',
            '🇩🇪 Berlin',
          ], now: '🇳🇱 Amsterdam'),
        ],
      );
      await pump(tester, const VnxHomeView());

      expect(find.text('Tap to enter'), findsOneWidget);
      expect(find.text('NOT PROTECTED'), findsOneWidget);
      expect(find.text('connection is not protected'), findsOneWidget);
      expect(find.byKey(const Key('home-wordmark')), findsOneWidget);
      expect(find.text('Backup'), findsOneWidget);
      // A flag at the start of a server's name becomes its country code.
      expect(find.byKey(const Key('server-code-NL')), findsOneWidget);
      expect(find.text('Amsterdam'), findsOneWidget);
      // Disconnected, nothing on the screen keeps animating.
      expect(tester.binding.transientCallbackCount, 0);
      // The current subscription is open; its servers are listed.
      expect(find.byKey(const Key('server-code-DE')), findsOneWidget);
      expect(find.text('Berlin'), findsOneWidget);
      // Only a gear and a plus on top.
      expect(find.byKey(const Key('home-settings')), findsOneWidget);
      expect(find.byKey(const Key('home-add')), findsOneWidget);

      await tester.tap(find.byKey(const Key('neon-connect')));
      await tester.pump(const Duration(milliseconds: 800));
      expect(setup.requests, [true]);
      expect(find.text("You're in the Matrix"), findsOneWidget);
      expect(find.text('PROTECTED'), findsOneWidget);
      expect(find.textContaining('connected · '), findsOneWidget);
      // Connected, the rain lights up and falls.
      await tester.pump(const Duration(milliseconds: 800));
      expect(
        tester.widget<MatrixRain>(find.byType(MatrixRain)).power,
        closeTo(1, 0.001),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('DIRECT and REJECT are not offered as servers', (tester) async {
      Group group({required String now}) => Group(
        type: GroupType.Selector,
        name: 'Servers',
        hidden: false,
        now: now,
        all: const [
          Proxy(name: 'DIRECT', type: 'Direct'),
          Proxy(name: 'REJECT', type: 'Reject'),
          Proxy(name: '🇫🇮 Helsinki', type: 'Vless'),
        ],
      );
      setUp_(
        profiles: [_profile(1, 'vnxMATRIX')],
        groups: [group(now: '🇫🇮 Helsinki')],
      );
      await pump(tester, const VnxHomeView());
      expect(find.text('Helsinki'), findsOneWidget);
      expect(find.text('DIRECT'), findsNothing);
      expect(find.text('REJECT'), findsNothing);

      // Chosen, it stays in sight: that is why nothing is protected.
      container.read(groupsProvider.notifier).value = indexGroupMembers([
        group(now: 'DIRECT'),
      ]);
      await tester.pump();
      expect(find.text('DIRECT'), findsWidgets);
      expect(find.text('REJECT'), findsNothing);
    });

    testWidgets('the fold arrow is on the left of the name', (tester) async {
      setUp_(
        profiles: [_profile(1, 'vnxMATRIX')],
        groups: [
          _group('Servers', ['🇳🇱 Amsterdam'], now: '🇳🇱 Amsterdam'),
        ],
      );
      await pump(tester, const VnxHomeView());
      final arrow = find.byKey(const Key('subscription-fold-1'));
      expect(
        tester.getCenter(arrow).dx,
        lessThan(tester.getCenter(find.text('vnxMATRIX').last).dx),
      );
      expect(tester.widget<AnimatedRotation>(arrow).turns, 0);
      await tester.tap(find.byKey(const Key('subscription-1')));
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedRotation>(arrow).turns, -0.25);
      expect(find.text('Amsterdam'), findsNothing);
    });

    testWidgets('a subscription shows its traffic and days left', (
      tester,
    ) async {
      final expire = DateTime.now().add(const Duration(days: 47, hours: 1));
      setUp_(
        profiles: [
          _profile(
            1,
            'vnxMATRIX',
            info: SubscriptionInfo(
              download: 25 * 1024 * 1024 * 1024,
              total: 100 * 1024 * 1024 * 1024,
              expire: expire.millisecondsSinceEpoch ~/ 1000,
            ),
          ),
        ],
        groups: [
          _group('Servers', ['🇩🇪 Frankfurt']),
        ],
      );
      await pump(tester, const VnxHomeView(), themeMode: ThemeMode.dark);
      expect(find.text('47 days'), findsOneWidget);
      expect(find.textContaining('/ 100'), findsOneWidget);
      // The server row names its protocol.
      expect(find.text('SS'), findsOneWidget);
      expect(tester.takeException(), isNull);
      // Подписка с датой окончания заводит фоновые таймеры приложения: даём
      // им отработать до конца теста.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('tapping another subscription makes it current', (
      tester,
    ) async {
      setUp_(
        profiles: [_profile(1, 'Main'), _profile(2, 'Backup')],
        groups: [
          _group('Servers', ['🇳🇱 Amsterdam']),
        ],
      );
      await pump(tester, const VnxHomeView());
      await tester.tap(find.byKey(const Key('subscription-2')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(container.read(currentProfileIdProvider), 2);
    });

    testWidgets('without subscriptions the home welcomes the person', (
      tester,
    ) async {
      setUp_();
      await pump(tester, const VnxHomeView(), themeMode: ThemeMode.dark);
      expect(
        find.textContaining('perfect Matrix', findRichText: true),
        findsOneWidget,
      );
      expect(find.byKey(const Key('welcome-telegram')), findsOneWidget);
      expect(find.byKey(const Key('welcome-have-key')), findsOneWidget);
      // No button to press before there is something to connect with.
      expect(find.byType(NeonConnectButton), findsNothing);
      expect(find.byKey(const Key('home-settings')), findsOneWidget);
      expect(setup.requests, isEmpty);
      expect(tester.takeException(), isNull);
      // Пустой список подписок запускает фоновые таймеры приложения: даём им
      // отработать до конца теста.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
    });
  });

  group('MatrixRain', () {
    Widget rain(double power, {bool still = false}) => MediaQuery(
      data: MediaQueryData(disableAnimations: still),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          width: 300,
          height: 400,
          child: MatrixRain(
            power: power,
            color: const Color(0xFF3BE08C),
            style: const TextStyle(),
          ),
        ),
      ),
    );

    testWidgets('falls only while lit and when motion is allowed', (
      tester,
    ) async {
      await tester.pumpWidget(rain(0));
      expect(tester.binding.transientCallbackCount, 0);

      await tester.pumpWidget(rain(1));
      expect(tester.binding.transientCallbackCount, 1);
      await tester.pump(const Duration(milliseconds: 400));

      await tester.pumpWidget(rain(1, still: true));
      expect(tester.binding.transientCallbackCount, 0);

      await tester.pumpWidget(rain(0));
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });

    test('columns and glyphs are the same on every run', () {
      expect(MatrixRainPainter.column(3), MatrixRainPainter.column(3));
      expect(
        MatrixRainPainter.glyphAt(4, 9, 120),
        MatrixRainPainter.glyphAt(4, 9, 120),
      );
      final glyph = MatrixRainPainter.glyphAt(4, 9, 120);
      expect(glyph, inInclusiveRange(0, MatrixRainPainter.glyphs.length - 1));
    });
  });

  test('on a phone the home is the only page: no bottom bar', () {
    final items = Navigation().getItems(hasProxies: true);
    final mobile = items
        .where((item) => item.modes.contains(NavigationItemMode.mobile))
        .map((item) => item.label)
        .toList();
    expect(mobile, [PageLabel.dashboard]);
  });
}
