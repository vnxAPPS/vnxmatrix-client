import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/proxies/built_in.dart';
import 'package:fl_clash/views/proxies/list.dart';
import 'package:fl_clash/views/proxies/tab.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

const _direct = Proxy(name: 'DIRECT', type: 'Direct');
const _reject = Proxy(name: 'REJECT', type: 'Reject');

Group _servers({String? now}) => Group(
  type: GroupType.Selector,
  name: 'vnxMATRIX',
  now: now,
  all: const [
    Proxy(name: 'Frankfurt', type: 'Vless'),
    _direct,
    Proxy(name: 'Istanbul', type: 'Vless'),
    _reject,
  ],
);

void main() {
  group('a list of servers', () {
    test('leaves out DIRECT and REJECT', () {
      expect(
        withoutBuiltInOutbounds(
          _servers(now: 'Frankfurt'),
        ).all.map((p) => p.name),
        ['Frankfurt', 'Istanbul'],
      );
    });

    test('keeps the one in use, so it shows why nothing is protected', () {
      expect(
        withoutBuiltInOutbounds(_servers(now: 'DIRECT')).all.map((p) => p.name),
        ['Frankfurt', 'DIRECT', 'Istanbul'],
      );
      expect(
        withoutBuiltInOutbounds(
          _servers(now: 'Frankfurt'),
          selected: 'REJECT',
        ).all.map((p) => p.name),
        ['Frankfurt', 'Istanbul', 'REJECT'],
      );
    });

    test('a group of nothing else keeps its choices', () {
      const ads = Group(
        type: GroupType.Selector,
        name: 'Ads',
        now: 'REJECT',
        all: [_reject, _direct],
      );
      expect(withoutBuiltInOutbounds(ads), same(ads));
    });

    test('a group without them is handed back as it is', () {
      final group = _servers().copyWith(
        all: const [Proxy(name: 'Frankfurt', type: 'Vless')],
      );
      expect(withoutBuiltInOutbounds(group), same(group));
    });
  });

  group('the All servers sheet', () {
    late ProviderContainer container;

    Future<void> pump(WidgetTester tester, Widget view) async {
      tester.view.physicalSize = const Size(400, 860);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final groups = [_servers(now: 'Frankfurt')];
      final profile = Profile.normal().copyWith(
        currentGroupName: 'vnxMATRIX',
        unfoldSet: const {'vnxMATRIX'},
      );
      container = ProviderContainer(
        overrides: [
          viewModeProvider.overrideWithValue(ViewMode.mobile),
          currentProfileIdProvider.overrideWithBuild((_, _) => profile.id),
          profilesProvider.overrideWith(() => TestProfiles([profile])),
          currentGroupsStateProvider.overrideWithValue(
            GroupsState(value: groups),
          ),
        ],
      );
      addTearDown(container.dispose);
      globalState.container = container;
      container.read(groupsProvider.notifier).value = groups;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: TestApp(
            homeBuilder: (child) => Scaffold(body: child),
            child: view,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final (layout, view) in [
      ('list', const ProxiesListView() as Widget),
      ('tabs', const ProxiesTabView()),
    ]) {
      testWidgets('offers servers only ($layout)', (tester) async {
        await pump(tester, view);

        // The list's header names the current one as well.
        expect(find.text('Frankfurt'), findsWidgets);
        expect(find.text('Istanbul'), findsOneWidget);
        expect(find.text('DIRECT'), findsNothing);
        expect(find.text('REJECT'), findsNothing);
      });
    }
  });
}
