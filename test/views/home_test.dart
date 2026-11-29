import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/home/home.dart';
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

Profile _profile(int id, String label) => Profile(
  id: id,
  type: ProfileType.url,
  url: 'https://sub.example.com/$id',
  label: label,
  autoUpdateDuration: Duration.zero,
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

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(locale: const Locale('en'), child: child),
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

    test('the triangle sits on the centre of the circle', () {
      const c = Offset(100, 100);
      final bounds = NeonPainter.triangle(c, 80).getBounds();
      // Centroid of an equilateral triangle: a third of the way up.
      expect(bounds.center.dx, closeTo(c.dx, 0.001));
      expect(bounds.top + bounds.height * 2 / 3, closeTo(c.dy, 0.001));
      expect(bounds.width, lessThan(160));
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

      expect(find.text('Tap to connect'), findsOneWidget);
      expect(find.text('vnxMATRIX'), findsOneWidget);
      expect(find.text('Backup'), findsOneWidget);
      // The current subscription is open; its servers are listed.
      expect(
        find.textContaining('Amsterdam', findRichText: true),
        findsOneWidget,
      );
      expect(find.textContaining('Berlin', findRichText: true), findsOneWidget);
      // Only a gear and a plus on top.
      expect(find.byKey(const Key('home-settings')), findsOneWidget);
      expect(find.byKey(const Key('home-add')), findsOneWidget);

      await tester.tap(find.byKey(const Key('neon-connect')));
      await tester.pump(const Duration(milliseconds: 800));
      expect(setup.requests, [true]);
      expect(find.textContaining('Connected'), findsOneWidget);
      expect(tester.takeException(), isNull);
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

    testWidgets('without subscriptions the button waits for one', (
      tester,
    ) async {
      setUp_();
      await pump(tester, const VnxHomeView());
      expect(find.text('Add a profile to get started'), findsOneWidget);
      expect(
        tester
            .widget<NeonConnectButton>(find.byType(NeonConnectButton))
            .onPressed,
        isNull,
      );
      expect(setup.requests, isEmpty);
      // Пустой список подписок запускает фоновые таймеры приложения: даём им
      // отработать до конца теста.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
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
