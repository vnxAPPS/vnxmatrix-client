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

import 'matrix_rain.dart';
import 'neon_button.dart';

const _mint = Color(defaultPrimaryColor);

/// Colours of the home that are the network's own rather than the theme's:
/// on a dark page the home is near black with a green cast, as on the
/// screens the network is named after.
class _HomeLook {
  _HomeLook(BuildContext context)
    : dark = Theme.of(context).brightness == Brightness.dark,
      colorScheme = context.colorScheme;

  final bool dark;
  final ColorScheme colorScheme;

  List<Color> get background => dark
      ? const [Color(0xFF071310), Color(0xFF030706)]
      : [
          Color.lerp(SurfaceLevel.page.colorOf(colorScheme), _mint, 0.07)!,
          SurfaceLevel.page.colorOf(colorScheme),
        ];

  Color get card => dark
      ? const Color(0xFF0B1512).withValues(alpha: 0.92)
      : SurfaceLevel.card.colorOf(colorScheme);

  Color get edge => dark
      ? Colors.white.withValues(alpha: 0.07)
      : colorScheme.outlineVariant.withValues(alpha: 0.6);

  Color get rain =>
      dark ? _mint : Color.lerp(_mint, colorScheme.onSurface, 0.35)!;

  double get rainOpacity => dark ? 1 : 0.55;
}

/// The vnxMATRIX home on a phone: what a person needs to get online and
/// nothing more. The name and two small buttons on top, the network's
/// triangle as one big round connect button over falling glyphs, and under
/// it the subscriptions, each folding open to its servers. Everything else
/// lives behind the gear.
class VnxHomeView extends ConsumerWidget {
  const VnxHomeView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final colorScheme = context.colorScheme;
    final look = _HomeLook(context);
    final profiles = ref.watch(profilesStateProvider).profiles;
    final isStart = ref.watch(isStartProvider);
    final suspended = isStart && ref.watch(suspendProvider);
    final runTime = ref.watch(runTimeProvider);
    final state = suspended
        ? NeonState.suspended
        : isStart
        ? NeonState.on
        : NeonState.off;
    final accent = switch (state) {
      NeonState.on => _mint,
      NeonState.suspended => NeonConnectButton.amber,
      NeonState.off => colorScheme.onSurfaceVariant,
    };
    final label = switch (state) {
      NeonState.on => appLocalizations.stop,
      NeonState.suspended => appLocalizations.suspended,
      NeonState.off => appLocalizations.start,
    };
    final title = state == NeonState.off
        ? appLocalizations.homeMatrixAwaits
        : appLocalizations.homeInMatrix;
    final connected = appLocalizations.connected.toLowerCase();
    final status = switch (state) {
      NeonState.suspended => appLocalizations.suspended,
      NeonState.on when runTime == null => connected,
      NeonState.on => '$connected · ${getTimeText(runTime)}',
      NeonState.off when profiles.isEmpty => appLocalizations.nullProfileDesc,
      NeonState.off => appLocalizations.tapToConnect,
    };

    return Material(
      type: MaterialType.transparency,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: look.background,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final buttonSize = math.min(
              260.0,
              math.min(
                constraints.maxWidth * 0.62,
                constraints.maxHeight * 0.34,
              ),
            );
            return Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: constraints.maxHeight * 0.6,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: state == NeonState.off ? 0 : 1),
                    duration: context.motionDuration(
                      const Duration(milliseconds: 700),
                    ),
                    builder: (context, power, _) => MatrixRain(
                      power: power,
                      color: state == NeonState.suspended
                          ? NeonConnectButton.amber
                          : look.rain,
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
                        padding: const EdgeInsets.fromLTRB(16, 8, 12, 0),
                        sliver: SliverToBoxAdapter(
                          child: _TopBar(lit: state == NeonState.on),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: Center(
                            child: _StatusPill(
                              key: const Key('home-pill'),
                              color: accent,
                              lit: state != NeonState.off,
                              label: switch (state) {
                                NeonState.on => appLocalizations.homeProtected,
                                NeonState.suspended =>
                                  appLocalizations.suspended.toUpperCase(),
                                NeonState.off =>
                                  appLocalizations.homeUnprotected,
                              },
                            ),
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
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
                          title,
                          key: const Key('home-title'),
                          textAlign: TextAlign.center,
                          style: AppTextStyle.title2
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.onSurface),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            status,
                            key: const Key('home-status'),
                            textAlign: TextAlign.center,
                            style: AppTextStyle.footnote
                                .of(context)
                                .toJetBrainsMono
                                .toTabular
                                .copyWith(color: accent),
                          ),
                        ),
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 28)),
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
                                    look: look,
                                  ),
                                ),
                            ],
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

/// The name with a terminal cursor on the left, a plus and a gear on the
/// right, each in a small square.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.lit});

  final bool lit;

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final colorScheme = context.colorScheme;
    final textStyle = AppTextStyle.headline
        .of(context)
        .toJetBrainsMono
        .copyWith(color: colorScheme.onSurface, letterSpacing: 1.2);
    return Row(
      children: [
        CustomPaint(
          size: const Size.square(20),
          painter: _LogoPainter(color: lit ? _mint : colorScheme.onSurface),
        ),
        const SizedBox(width: 10),
        Text(appName, style: textStyle),
        _Cursor(
          active: lit,
          style: textStyle.copyWith(color: _mint),
        ),
        const Spacer(),
        AddProfileMenu(
          builder: (open) => _SquareButton(
            key: const Key('home-add'),
            tooltip: appLocalizations.addProfile,
            glyph: AppGlyphs.add,
            onPressed: open,
          ),
        ),
        const SizedBox(width: 8),
        _SquareButton(
          key: const Key('home-settings'),
          tooltip: appLocalizations.settings,
          glyph: AppGlyphs.settings,
          onPressed: () => BaseNavigator.push(context, const ToolsView()),
        ),
      ],
    );
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      NeonPainter.triangle(
        size.center(Offset(0, size.height * 0.08)),
        size.shortestSide * 0.62,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.shortestSide * 0.1
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.color != color;
}

/// A terminal cursor after the name: blinks while connected, stands still
/// otherwise.
class _Cursor extends StatefulWidget {
  const _Cursor({required this.active, required this.style});

  final bool active;
  final TextStyle style;

  @override
  State<_Cursor> createState() => _CursorState();
}

class _CursorState extends State<_Cursor> with SingleTickerProviderStateMixin {
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 530),
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Cursor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final blink = widget.active && !context.disableAnimations;
    if (blink && !_blink.isAnimating) {
      _blink.repeat(reverse: true);
    } else if (!blink && _blink.isAnimating) {
      _blink
        ..stop()
        ..value = 1;
    }
  }

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: CurvedAnimation(parent: _blink, curve: Curves.easeInOutExpo),
      child: Text('_', style: widget.style),
    );
  }
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({
    super.key,
    required this.tooltip,
    required this.glyph,
    required this.onPressed,
  });

  final String tooltip;
  final Glyph glyph;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final look = _HomeLook(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(42),
        minimumSize: const Size.square(42),
        backgroundColor: look.dark
            ? Colors.white.withValues(alpha: 0.04)
            : look.card,
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.md,
          side: BorderSide(color: look.edge),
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: ShapeDecoration(
        color: color.withValues(alpha: lit ? 0.1 : 0.06),
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.full,
          side: BorderSide(color: color.withValues(alpha: lit ? 0.5 : 0.3)),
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
                  BoxShadow(color: color.withValues(alpha: 0.8), blurRadius: 6),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: AppTextStyle.caption1
                .of(context, emphasized: true)
                .toJetBrainsMono
                .copyWith(color: color, letterSpacing: 1.6),
          ),
        ],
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
  final _HomeLook look;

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
    final look = widget.look;
    final current = ref.watch(currentProfileIdProvider) == widget.profile.id;
    final open = current && _open;
    final usage = _info?.usage;
    final days = _daysLeft;
    final label = widget.profile.realLabel;
    final mono = AppTextStyle.caption1.of(context).toJetBrainsMono.toTabular;
    return AnimatedContainer(
      duration: context.motionDuration(const Duration(milliseconds: 250)),
      decoration: ShapeDecoration(
        color: look.card,
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.xl,
          side: BorderSide(
            color: current ? _mint.withValues(alpha: 0.4) : look.edge,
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
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: context.motionDuration(
                        const Duration(milliseconds: 250),
                      ),
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: ShapeDecoration(
                        color: current
                            ? _mint.withValues(alpha: 0.12)
                            : colorScheme.onSurface.withValues(alpha: 0.05),
                        shape: RoundedSuperellipseBorder(
                          borderRadius: AppRadius.md,
                          side: BorderSide(
                            color: current
                                ? _mint.withValues(alpha: 0.45)
                                : look.edge,
                          ),
                        ),
                      ),
                      child: EmojiText(
                        label.isEmpty
                            ? '·'
                            : label.characters.first.toUpperCase(),
                        style: AppTextStyle.headline
                            .of(context)
                            .toJetBrainsMono
                            .copyWith(
                              color: current
                                  ? _mint
                                  : colorScheme.onSurfaceVariant,
                            ),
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
                            style: mono.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (days != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        context.appLocalizations.profileDaysFigure(days),
                        key: Key('subscription-days-${widget.profile.id}'),
                        style: mono.copyWith(
                          color: days <= 3
                              ? NeonConnectButton.amber
                              : current
                              ? _mint
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(width: 4),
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
          if (usage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: _UsageBar(usage: usage, lit: current),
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

/// How much of the subscription's traffic is used: a thin mint line, amber
/// near the end.
class _UsageBar extends StatelessWidget {
  const _UsageBar({required this.usage, required this.lit});

  final double usage;
  final bool lit;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final fill = usage >= 0.9
        ? NeonConnectButton.amber
        : lit
        ? _mint
        : colorScheme.onSurfaceVariant;
    return SizedBox(
      height: 3,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: colorScheme.onSurface.withValues(alpha: 0.08),
          shape: AppShape.full,
        ),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: FractionallySizedBox(
            widthFactor: math.max(usage, 0.02),
            heightFactor: 1,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: fill,
                shape: AppShape.full,
                shadows: [
                  if (lit)
                    BoxShadow(
                      color: fill.withValues(alpha: 0.6),
                      blurRadius: 6,
                    ),
                ],
              ),
            ),
          ),
        ),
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
    final mono = AppTextStyle.caption1.of(context).toJetBrainsMono.toTabular;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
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
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: ShapeDecoration(
              color: selected ? _mint.withValues(alpha: 0.09) : null,
              shape: RoundedSuperellipseBorder(
                borderRadius: AppRadius.md,
                side: BorderSide(
                  color: selected
                      ? _mint.withValues(alpha: 0.3)
                      : Colors.transparent,
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      EmojiText(
                        proxy.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.body.of(
                          context,
                          emphasized: selected,
                        ),
                      ),
                      Text(
                        proxy.type.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: mono.copyWith(
                          color: colorScheme.onSurfaceVariant,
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
                    style: mono.copyWith(color: colorScheme.delayColor(delay)),
                  ),
                ],
                const SizedBox(width: 8),
                AnimatedOpacity(
                  opacity: selected ? 1 : 0,
                  duration: context.motionDuration(
                    const Duration(milliseconds: 200),
                  ),
                  child: const GlyphIcon(
                    AppGlyphs.check,
                    color: _mint,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
