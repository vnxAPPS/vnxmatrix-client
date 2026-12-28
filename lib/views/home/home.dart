import 'dart:async';
import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/widgets/proxy_groups.dart'
    show showProxiesSheet;
import 'package:fl_clash/views/proxies/card.dart' show selectGroupProxy;
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'add_key.dart';
import 'look.dart';
import 'matrix_rain.dart';
import 'neon_button.dart';
import 'ended.dart';
import 'rows.dart';
import 'settings.dart';
import 'subscription.dart';
import 'welcome.dart';

/// The vnxMATRIX home on a phone, after the brand book: the mark and the
/// name with a plus and the settings on top, the portal mark as one big round
/// connect button over falling glyphs, and under it the subscriptions, each
/// folding open to its servers. Everything else lives behind the settings.
/// Without a subscription the home welcomes the person instead.
class VnxHomeView extends ConsumerWidget {
  const VnxHomeView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final look = HomeLook(context);
    final profiles = ref.watch(profilesStateProvider).profiles;
    final isStart = ref.watch(isStartProvider);
    final suspended = isStart && ref.watch(suspendProvider);
    final state = suspended
        ? NeonState.suspended
        : isStart
        ? NeonState.on
        : NeonState.off;
    final welcome = profiles.isEmpty;

    return Material(
      color: look.page,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final buttonSize = math.min(
            280.0,
            math.min(constraints.maxWidth * 0.66, constraints.maxHeight * 0.36),
          );
          return Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: constraints.maxHeight * (welcome ? 0.75 : 0.62),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: state == NeonState.off ? 0 : 1),
                  duration: context.motionDuration(
                    const Duration(milliseconds: 700),
                  ),
                  builder: (context, power, _) => MatrixRain(
                    power: power,
                    color: state == NeonState.suspended
                        ? NeonConnectButton.amber
                        : look.rain(welcome ? 1 : power),
                    opacity: look.rainOpacity,
                    style: AppTextStyle.footnote.of(context).toJetBrainsMono,
                  ),
                ),
              ),
              SafeArea(
                bottom: false,
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                      sliver: SliverToBoxAdapter(
                        child: _TopBar(look: look, showName: !welcome),
                      ),
                    ),
                    if (welcome)
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          0,
                          24,
                          32 + context.bottomInset,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: VnxWelcome(
                            minHeight: math.max(
                              0,
                              constraints.maxHeight -
                                  MediaQuery.paddingOf(context).top -
                                  52 -
                                  32 -
                                  context.bottomInset,
                            ),
                          ),
                        ),
                      )
                    else ...[
                      SliverToBoxAdapter(
                        child: _Connect(
                          look: look,
                          state: state,
                          buttonSize: buttonSize,
                        ),
                      ),
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          24,
                          20,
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
                                  look: look,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The capsule, the button and the two lines under it.
class _Connect extends ConsumerWidget {
  const _Connect({
    required this.look,
    required this.state,
    required this.buttonSize,
  });

  final HomeLook look;
  final NeonState state;
  final double buttonSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final runTime = ref.watch(runTimeProvider);
    final connected = appLocalizations.connected.toLowerCase();
    final (pill, pillColor) = switch (state) {
      NeonState.on => (appLocalizations.homeProtected, look.accent),
      NeonState.suspended => (
        appLocalizations.suspended.toUpperCase(),
        NeonConnectButton.amber,
      ),
      NeonState.off => (appLocalizations.homeUnprotected, look.warning),
    };
    final title = switch (state) {
      NeonState.off => appLocalizations.homeTapToEnter,
      _ => appLocalizations.homeInMatrix,
    };
    final (status, statusColor) = switch (state) {
      NeonState.suspended => (
        appLocalizations.suspended,
        NeonConnectButton.amber,
      ),
      NeonState.on when runTime == null => (connected, look.accent),
      NeonState.on => ('$connected · ${getTimeText(runTime)}', look.accent),
      NeonState.off => (appLocalizations.homeNotProtected, look.muted),
    };
    return Column(
      children: [
        const SizedBox(height: 14),
        _StatusPill(
          key: const Key('home-pill'),
          color: pillColor,
          lit: state != NeonState.off,
          label: pill,
        ),
        NeonConnectButton(
          state: state,
          label: switch (state) {
            NeonState.on => appLocalizations.stop,
            NeonState.suspended => appLocalizations.suspended,
            NeonState.off => appLocalizations.start,
          },
          size: buttonSize,
          // An ended subscription asks before it connects.
          onPressed: () => unawaited(toggleRunningOrExplainEnded(context, ref)),
        ),
        Text(
          title,
          key: const Key('home-title'),
          textAlign: TextAlign.center,
          style: AppTextStyle.title3
              .of(context)
              .toBrandHeavy
              .copyWith(color: look.text),
        ),
        const SizedBox(height: 2),
        Text(
          status,
          key: const Key('home-status'),
          textAlign: TextAlign.center,
          style: AppTextStyle.footnote
              .of(context)
              .toJetBrainsMono
              .toTabular
              .copyWith(color: statusColor),
        ),
      ],
    );
  }
}

/// The mark and the name on the left, a plus and the settings on the right,
/// each in a small square.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.look, required this.showName});

  final HomeLook look;

  /// The welcome screen shows the name large; the bar leaves it out there.
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          if (showName) ...[
            const Image(
              image: NeonConnectButton.neonMark,
              width: 28,
              filterQuality: FilterQuality.medium,
            ),
            const SizedBox(width: 8),
            BrandWordmark(
              key: const Key('home-wordmark'),
              name: appName,
              style: AppTextStyle.headline.of(context),
            ),
          ],
          const Spacer(),
          Consumer(
            builder: (context, ref, _) => _SquareButton(
              key: const Key('home-add'),
              look: look,
              tooltip: appLocalizations.addKeyTitle,
              glyph: AppGlyphs.add,
              onPressed: () => unawaited(showAddKeySheet(context, ref)),
            ),
          ),
          const SizedBox(width: 8),
          _SquareButton(
            key: const Key('home-settings'),
            look: look,
            tooltip: appLocalizations.settings,
            glyph: AppGlyphs.sliders,
            onPressed: () =>
                BaseNavigator.push(context, const VnxSettingsView()),
          ),
        ],
      ),
    );
  }
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({
    super.key,
    required this.look,
    required this.tooltip,
    required this.glyph,
    required this.onPressed,
  });

  final HomeLook look;
  final String tooltip;
  final Glyph glyph;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(44),
        minimumSize: const Size.square(44),
        foregroundColor: look.icon,
        backgroundColor: look.dark
            ? BrandColors.surface.withValues(alpha: 0.8)
            : look.card,
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.all(14),
          side: BorderSide(
            color: look.dark
                ? BrandColors.neon.withValues(alpha: 0.2)
                : look.edge,
          ),
        ),
      ),
      icon: GlyphIcon(glyph, size: 20),
    );
  }
}

/// "Protected" or not, in a small capsule over the button.
class _StatusPill extends StatelessWidget {
  const _StatusPill({
    super.key,
    required this.color,
    required this.lit,
    required this.label,
  });

  final Color color;
  final bool lit;
  final String label;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: context.motionDuration(const Duration(milliseconds: 300)),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: ShapeDecoration(
        color: color.withValues(alpha: lit ? 0.1 : 0.08),
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.full,
          side: BorderSide(color: color.withValues(alpha: lit ? 0.35 : 0.3)),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              boxShadow: [
                if (lit)
                  BoxShadow(
                    color: color.withValues(alpha: 0.9),
                    blurRadius: 10,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: AppTextStyle.caption2
                .of(context, emphasized: true)
                .toJetBrainsMono
                .copyWith(color: color, letterSpacing: 2.2),
          ),
        ],
      ),
    );
  }
}

/// A small square with a short label, such as a country code: the brand
/// book's tag in front of a server or subscription.
class _Tag extends StatelessWidget {
  const _Tag({required this.look, required this.lit, required this.child});

  final HomeLook look;
  final bool lit;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: context.motionDuration(const Duration(milliseconds: 200)),
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: lit ? look.accent.withValues(alpha: 0.14) : null,
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.all(11),
          side: BorderSide(
            color: lit
                ? Colors.transparent
                : look.accent.withValues(alpha: 0.25),
          ),
        ),
      ),
      child: DefaultTextStyle.merge(
        style: AppTextStyle.caption1
            .of(context, emphasized: true)
            .toJetBrainsMono
            .copyWith(color: lit ? look.accent : look.icon),
        child: IconTheme.merge(
          data: IconThemeData(color: lit ? look.accent : look.icon, size: 18),
          child: child,
        ),
      ),
    );
  }
}

/// One subscription: its name, traffic and days left, folding open to its
/// servers. Only the current subscription is loaded in the core, so tapping
/// another one makes it current first.
class _SubscriptionTile extends ConsumerStatefulWidget {
  const _SubscriptionTile({
    super.key,
    required this.profile,
    required this.look,
  });

  final Profile profile;
  final HomeLook look;

  @override
  ConsumerState<_SubscriptionTile> createState() => _SubscriptionTileState();
}

class _SubscriptionTileState extends ConsumerState<_SubscriptionTile> {
  var _open = true;

  SubscriptionInfo? get _info => widget.profile.type == ProfileType.url
      ? widget.profile.subscriptionInfo
      : null;

  String _subtitle(BuildContext context) {
    final info = _info;
    if (info != null && (info.total > 0 || info.upload + info.download > 0)) {
      final used = info.upload + info.download;
      return info.total > 0
          ? '${used.quota.show} / ${info.total.quota.show}'
          : used.quota.show;
    }
    final appLocalizations = context.appLocalizations;
    return switch (widget.profile.type) {
      ProfileType.url => appLocalizations.profileTypeSubscription,
      ProfileType.file => appLocalizations.profileTypeFile,
      ProfileType.custom => appLocalizations.profileTypeCustom,
    };
  }

  int? get _daysLeft {
    final expire = _info?.expireDate;
    if (expire == null) {
      return null;
    }
    return math.max(0, expire.difference(DateTime.now()).inDays);
  }

  void _openDetails() => unawaited(
    BaseNavigator.push(
      context,
      VnxSubscriptionView(profileId: widget.profile.id),
    ),
  );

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
    final look = widget.look;
    final current = ref.watch(currentProfileIdProvider) == widget.profile.id;
    final open = current && _open;
    final usage = _info?.usage;
    final days = _daysLeft;
    final ended = subscriptionEndOf(widget.profile) == SubscriptionEnd.expired;
    final label = widget.profile.realLabel;
    final mono = AppTextStyle.caption2.of(context).toJetBrainsMono.toTabular;
    return AnimatedContainer(
      duration: context.motionDuration(const Duration(milliseconds: 250)),
      decoration: ShapeDecoration(
        color: look.card,
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.all(22),
          side: BorderSide(
            color: current ? look.accent.withValues(alpha: 0.35) : look.edge,
          ),
        ),
      ),
      child: Column(
        children: [
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: Key('subscription-${widget.profile.id}'),
              customBorder: AppShape.all(22),
              mouseCursor: clickableCursor,
              onTap: () => _tap(current),
              // Долгое нажатие — сразу подробности: продлить, обновить,
              // удалить.
              onLongPress: _openDetails,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 14, 14, 14),
                child: Row(
                  children: [
                    // На левом краю, как у Happ: вправо — свёрнуто, вниз —
                    // серверы открыты.
                    AnimatedRotation(
                      key: Key('subscription-fold-${widget.profile.id}'),
                      turns: open
                          ? 0
                          : Directionality.of(context) == TextDirection.rtl
                          ? 0.25
                          : -0.25,
                      duration: context.motionDuration(
                        const Duration(milliseconds: 250),
                      ),
                      child: GlyphIcon(
                        AppGlyphs.chevronDown,
                        color: current ? look.accent : look.muted,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 6),
                    _Tag(
                      look: look,
                      lit: current,
                      child: EmojiText(
                        label.isEmpty
                            ? '·'
                            : label.characters.first.toUpperCase(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          EmojiText(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.subheadline
                                .of(context)
                                .toBrandBold
                                .copyWith(color: look.text),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _subtitle(context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: mono.copyWith(color: look.muted),
                          ),
                        ],
                      ),
                    ),
                    if (days != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        ended
                            ? context.appLocalizations.subscriptionEnded
                            : context.appLocalizations.profileDaysFigure(days),
                        key: Key('subscription-days-${widget.profile.id}'),
                        style: AppTextStyle.footnote
                            .of(context, emphasized: true)
                            .toJetBrainsMono
                            .copyWith(
                              color: ended
                                  ? look.warning
                                  : days <= 3
                                  ? NeonConnectButton.amber
                                  : current
                                  ? look.accent
                                  : look.muted,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (usage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: HomeUsageBar(usage: usage, lit: current, look: look),
            ),
          AnimatedSize(
            duration: context.motionDuration(const Duration(milliseconds: 250)),
            curve: Curves.easeInOutCubic,
            alignment: Alignment.topCenter,
            child: open
                ? Column(
                    children: [
                      _ServerList(look: look),
                      _DetailsLink(
                        key: Key('subscription-details-${widget.profile.id}'),
                        look: look,
                        onTap: _openDetails,
                      ),
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// The way to the subscription's own page, under its servers.
class _DetailsLink extends StatelessWidget {
  const _DetailsLink({super.key, required this.look, required this.onTap});

  final HomeLook look;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: AppShape.all(14),
          mouseCursor: clickableCursor,
          onTap: onTap,
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: ShapeDecoration(
              shape: RoundedSuperellipseBorder(
                borderRadius: AppRadius.all(14),
                side: BorderSide(color: look.edge),
              ),
            ),
            child: Row(
              children: [
                GlyphIcon(AppGlyphs.info, size: 18, color: look.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.appLocalizations.subscriptionDetails,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.subheadline
                        .of(context)
                        .toBrandBold
                        .copyWith(color: look.accent),
                  ),
                ),
                GlyphIcon(
                  AppGlyphs.chevronForward,
                  size: 18,
                  color: look.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Mihomo's own outbounds, which a panel's template may list among the
/// servers: DIRECT sends traffic past the VPN, REJECT drops it. No VPN app
/// shows them as servers, so the home leaves them out, unless one is the
/// choice, so a person sees why nothing is protected.
const _builtInOutboundTypes = {
  'direct',
  'reject',
  'rejectdrop',
  'pass',
  'compatible',
  'dns',
};

@visibleForTesting
bool isBuiltInOutbound(Proxy proxy) =>
    _builtInOutboundTypes.contains(proxy.type.toLowerCase());

class _ServerList extends ConsumerWidget {
  const _ServerList({required this.look});

  final HomeLook look;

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
          style: AppTextStyle.body.of(context).copyWith(color: look.muted),
        ),
      );
    }
    final selected = ref.watch(selectedProxyNameProvider(group.name));
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Column(
        children: [
          for (final proxy in group.all)
            if (!isBuiltInOutbound(proxy) || proxy.name == selected)
              _ServerRow(
                look: look,
                group: group,
                proxy: proxy,
                selected: proxy.name == selected,
              ),
          if (groups.length > 1)
            TextButton(
              key: const Key('home-all-servers'),
              onPressed: () => showProxiesSheet(context, groupName: group.name),
              style: TextButton.styleFrom(foregroundColor: look.accent),
              child: Text(appLocalizations.allServers),
            ),
        ],
      ),
    );
  }
}

class _ServerRow extends ConsumerWidget {
  const _ServerRow({
    required this.look,
    required this.group,
    required this.proxy,
    required this.selected,
  });

  final HomeLook look;
  final Group group;
  final Proxy proxy;
  final bool selected;

  /// "DE" and "Frankfurt" for "🇩🇪 Frankfurt": a flag at the start of a
  /// server's name becomes its country code.
  static (String?, String) splitFlag(String name) {
    final runes = name.runes.toList();
    bool regional(int rune) => rune >= 0x1F1E6 && rune <= 0x1F1FF;
    if (runes.length < 2 || !regional(runes[0]) || !regional(runes[1])) {
      return (null, name);
    }
    final code = String.fromCharCodes([
      runes[0] - 0x1F1E6 + 0x41,
      runes[1] - 0x1F1E6 + 0x41,
    ]);
    final rest = String.fromCharCodes(runes.skip(2)).trim();
    return (code, rest.isEmpty ? name : rest);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final delay = ref.watch(
      delayProvider(proxyName: proxy.name, testUrl: group.testUrl),
    );
    final (code, name) = splitFlag(proxy.name);
    final mono = AppTextStyle.caption2.of(context).toJetBrainsMono.toTabular;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: Key('server-${proxy.name}'),
          customBorder: AppShape.all(16),
          mouseCursor: clickableCursor,
          onTap: () => selectGroupProxy(
            ref,
            groupName: group.name,
            groupType: group.type,
            proxyName: proxy.name,
          ),
          child: AnimatedContainer(
            duration: context.motionDuration(const Duration(milliseconds: 200)),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            decoration: ShapeDecoration(
              color: selected ? look.accent.withValues(alpha: 0.06) : null,
              shape: RoundedSuperellipseBorder(
                borderRadius: AppRadius.all(16),
                side: BorderSide(
                  color: selected
                      ? look.accent.withValues(alpha: 0.22)
                      : Colors.transparent,
                ),
              ),
            ),
            child: Row(
              children: [
                _Tag(
                  look: look,
                  lit: selected,
                  child: code == null
                      ? const GlyphIcon(AppGlyphs.globe)
                      : Text(code, key: Key('server-code-$code')),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      EmojiText(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.subheadline
                            .of(context)
                            .toBrandBold
                            .copyWith(color: look.text),
                      ),
                      Text(
                        proxy.type.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: mono.copyWith(
                          color: look.muted,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
                if (delay != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    delay > 0
                        ? '$delay ms'
                        : delayFailureText(delay, context.appLocalizations),
                    style: AppTextStyle.footnote
                        .of(context, emphasized: true)
                        .toJetBrainsMono
                        .toTabular
                        .copyWith(
                          color: delay > 0 && delay < 300
                              ? look.accent
                              : context.colorScheme.delayColor(delay),
                        ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
