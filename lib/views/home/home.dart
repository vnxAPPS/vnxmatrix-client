import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/widgets/proxy_groups.dart'
    show showProxiesSheet;
import 'package:fl_clash/views/profiles/add.dart';
import 'package:fl_clash/views/profiles/profiles.dart';
import 'package:fl_clash/views/proxies/card.dart' show selectGroupProxy;
import 'package:fl_clash/views/tools.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'neon_button.dart';

/// The vnxMATRIX home on a phone: nothing but what a person needs to get
/// online. A small gear and plus on top, the network's triangle as one big
/// round connect button, and under it the subscriptions, each folding open
/// to its servers. Everything else lives behind the gear.
class VnxHomeView extends ConsumerWidget {
  const VnxHomeView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final colorScheme = context.colorScheme;
    final profiles = ref.watch(profilesStateProvider).profiles;
    final isStart = ref.watch(isStartProvider);
    final suspended = isStart && ref.watch(suspendProvider);
    final runTime = ref.watch(runTimeProvider);
    final state = suspended
        ? NeonState.suspended
        : isStart
        ? NeonState.on
        : NeonState.off;
    final label = suspended
        ? appLocalizations.suspended
        : isStart
        ? appLocalizations.stop
        : appLocalizations.start;
    final status = suspended
        ? appLocalizations.suspended
        : isStart
        ? runTime == null
              ? appLocalizations.connected
              : '${appLocalizations.connected} · ${getTimeText(runTime)}'
        : profiles.isEmpty
        ? appLocalizations.nullProfileDesc
        : appLocalizations.tapToConnect;

    return Material(
      color: SurfaceLevel.page.colorOf(colorScheme),
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final buttonSize = math.min(
              280.0,
              math.min(
                constraints.maxWidth * 0.64,
                constraints.maxHeight * 0.36,
              ),
            );
            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                  sliver: SliverToBoxAdapter(child: _TopBar()),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 12),
                    child: Center(
                      child: NeonConnectButton(
                        state: state,
                        label: label,
                        size: buttonSize,
                        onPressed: profiles.isEmpty
                            ? null
                            : () => ref
                                  .read(commonActionProvider.notifier)
                                  .toggleRunning(),
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Text(
                    status,
                    key: const Key('home-status'),
                    textAlign: TextAlign.center,
                    style: AppTextStyle.headline
                        .of(context, emphasized: true)
                        .copyWith(
                          color: state == NeonState.off
                              ? colorScheme.onSurfaceVariant
                              : colorScheme.onSurface,
                        ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
                if (profiles.isNotEmpty)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      0,
                      16,
                      24 + context.bottomInset,
                    ),
                    sliver: SliverList.list(
                      children: [
                        for (final profile in profiles)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _SubscriptionTile(
                              key: ValueKey(profile.id),
                              profile: profile,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    return Row(
      children: [
        IconButton(
          key: const Key('home-settings'),
          tooltip: appLocalizations.settings,
          onPressed: () => BaseNavigator.push(context, const ToolsView()),
          icon: const GlyphIcon(AppGlyphs.settings),
        ),
        const Spacer(),
        AddProfileMenu(
          builder: (open) => IconButton(
            key: const Key('home-add'),
            tooltip: appLocalizations.addProfile,
            onPressed: open,
            icon: const GlyphIcon(AppGlyphs.add),
          ),
        ),
      ],
    );
  }
}

/// One subscription: its name and traffic, folding open to its servers. Only
/// the current subscription is loaded in the core, so tapping another one
/// makes it current first.
class _SubscriptionTile extends ConsumerStatefulWidget {
  const _SubscriptionTile({super.key, required this.profile});

  final Profile profile;

  @override
  ConsumerState<_SubscriptionTile> createState() => _SubscriptionTileState();
}

class _SubscriptionTileState extends ConsumerState<_SubscriptionTile> {
  var _open = true;

  String _subtitle(BuildContext context) {
    final profile = widget.profile;
    final info = profile.type == ProfileType.url
        ? profile.subscriptionInfo
        : null;
    final appLocalizations = context.appLocalizations;
    if (info != null && info.usage != null) {
      final used = info.upload + info.download;
      final traffic = info.total > 0
          ? '${used.quota.show} / ${info.total.quota.show}'
          : used.quota.show;
      final expire = info.expireDate;
      return expire == null
          ? traffic
          : '$traffic · ${expire.toLocal().toString().substring(0, 10)}';
    }
    return switch (profile.type) {
      ProfileType.url => appLocalizations.profileTypeSubscription,
      ProfileType.file => appLocalizations.profileTypeFile,
      ProfileType.custom => appLocalizations.profileTypeCustom,
    };
  }

  void _tap(bool current) {
    if (!current) {
      ref.read(currentProfileIdProvider.notifier).value = widget.profile.id;
      setState(() => _open = true);
      return;
    }
    setState(() => _open = !_open);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final current = ref.watch(currentProfileIdProvider) == widget.profile.id;
    final open = current && _open;
    const mint = Color(defaultPrimaryColor);
    return AnimatedContainer(
      duration: context.motionDuration(const Duration(milliseconds: 250)),
      decoration: ShapeDecoration(
        color: SurfaceLevel.card.colorOf(colorScheme),
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.xl,
          side: BorderSide(
            color: current
                ? mint.withValues(alpha: 0.55)
                : colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
      ),
      child: Column(
        children: [
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: Key('subscription-${widget.profile.id}'),
              customBorder: AppShape.xl,
              mouseCursor: clickableCursor,
              onTap: () => _tap(current),
              // Долгое нажатие — управление подписками: обновить,
              // переименовать, удалить.
              onLongPress: () =>
                  BaseNavigator.push(context, const ProfilesView()),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: context.motionDuration(
                        const Duration(milliseconds: 250),
                      ),
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: current ? mint : colorScheme.outlineVariant,
                        boxShadow: [
                          if (current)
                            BoxShadow(
                              color: mint.withValues(alpha: 0.6),
                              blurRadius: 8,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          EmojiText(
                            widget.profile.realLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.body.of(
                              context,
                              emphasized: true,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _subtitle(context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.caption1
                                .of(context)
                                .copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: open ? 0.5 : 0,
                      duration: context.motionDuration(
                        const Duration(milliseconds: 250),
                      ),
                      child: GlyphIcon(
                        AppGlyphs.chevronDown,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: context.motionDuration(const Duration(milliseconds: 250)),
            curve: Curves.easeInOutCubic,
            alignment: Alignment.topCenter,
            child: open
                ? const _ServerList()
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// The servers of the current subscription: its first selector group, which
/// in a panel's subscription is the list of servers.
class _ServerList extends ConsumerWidget {
  const _ServerList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final groups = ref.watch(visibleGroupsStateProvider).value;
    final selectors = groups.where((group) => group.type == GroupType.Selector);
    final group = selectors.isNotEmpty ? selectors.first : groups.firstOrNull;
    if (group == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Text(
          '—',
          style: AppTextStyle.body
              .of(context)
              .copyWith(color: context.colorScheme.onSurfaceVariant),
        ),
      );
    }
    final selected = ref.watch(selectedProxyNameProvider(group.name));
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Column(
        children: [
          for (final proxy in group.all)
            _ServerRow(
              group: group,
              proxy: proxy,
              selected: proxy.name == selected,
            ),
          if (groups.length > 1)
            TextButton(
              key: const Key('home-all-servers'),
              onPressed: () => showProxiesSheet(context, groupName: group.name),
              child: Text(appLocalizations.allServers),
            ),
        ],
      ),
    );
  }
}

class _ServerRow extends ConsumerWidget {
  const _ServerRow({
    required this.group,
    required this.proxy,
    required this.selected,
  });

  final Group group;
  final Proxy proxy;
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = context.colorScheme;
    final delay = ref.watch(
      delayProvider(proxyName: proxy.name, testUrl: group.testUrl),
    );
    const mint = Color(defaultPrimaryColor);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: Key('server-${proxy.name}'),
        customBorder: AppShape.md,
        mouseCursor: clickableCursor,
        onTap: () => selectGroupProxy(
          ref,
          groupName: group.name,
          groupType: group.type,
          proxyName: proxy.name,
        ),
        child: AnimatedContainer(
          duration: context.motionDuration(const Duration(milliseconds: 200)),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          decoration: ShapeDecoration(
            shape: AppShape.md,
            color: selected ? mint.withValues(alpha: 0.12) : null,
          ),
          child: Row(
            children: [
              Expanded(
                child: EmojiText(
                  proxy.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.body.of(context, emphasized: selected),
                ),
              ),
              if (delay != null) ...[
                const SizedBox(width: 8),
                Text(
                  delay > 0
                      ? '$delay ms'
                      : delayFailureText(delay, context.appLocalizations),
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: colorScheme.delayColor(delay)),
                ),
              ],
              const SizedBox(width: 8),
              AnimatedOpacity(
                opacity: selected ? 1 : 0,
                duration: context.motionDuration(
                  const Duration(milliseconds: 200),
                ),
                child: const GlyphIcon(AppGlyphs.check, color: mint, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
