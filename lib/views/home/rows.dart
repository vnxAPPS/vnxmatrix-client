import 'dart:math' as math;

import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'look.dart';
import 'neon_button.dart';

/// A surface card with a hairline, as the subscription card on the home.
class HomeCard extends StatelessWidget {
  const HomeCard({super.key, required this.look, required this.children});

  final HomeLook look;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: look.card,
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.all(22),
          side: BorderSide(color: look.edge),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(children: children),
      ),
    );
  }
}

/// The glyph in a small square with a green hairline, as a server's code.
class HomeGlyphTag extends StatelessWidget {
  const HomeGlyphTag({super.key, required this.look, required this.glyph});

  final HomeLook look;
  final Glyph glyph;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.all(11),
          side: BorderSide(color: look.accent.withValues(alpha: 0.25)),
        ),
      ),
      child: GlyphIcon(glyph, size: 18, color: look.icon),
    );
  }
}

class HomeRow extends StatelessWidget {
  const HomeRow({
    super.key,
    required this.look,
    required this.glyph,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.external = false,
    required this.onTap,
  });

  final HomeLook look;
  final Glyph glyph;
  final String title;
  final String? subtitle;

  /// The current choice, on the right.
  final String? value;
  final Widget? trailing;

  /// Opens outside the app: an arrow out instead of a chevron.
  final bool external;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        customBorder: AppShape.all(16),
        mouseCursor: clickableCursor,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              HomeGlyphTag(look: look, glyph: glyph),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyle.subheadline
                          .of(context)
                          .toBrandBold
                          .copyWith(color: look.text),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: AppTextStyle.footnote
                            .of(context)
                            .toBrandMedium
                            .copyWith(color: look.muted),
                      ),
                  ],
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    value!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.footnote
                        .of(context, emphasized: true)
                        .toBrand
                        .copyWith(color: look.accent),
                  ),
                ),
              ],
              const SizedBox(width: 6),
              trailing ??
                  GlyphIcon(
                    external
                        ? AppGlyphs.openExternal
                        : AppGlyphs.chevronForward,
                    size: 18,
                    color: look.muted,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens [builder]'s content in a bottom sheet in the home's look. The
/// sheet paints itself from the theme it is built in, so a theme switched
/// while it is open (the system going dark at sunset) repaints it too;
/// colours handed to [showModalBottomSheet] are fixed when it opens.
Future<T?> showHomeSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.transparent,
  elevation: 0,
  builder: (_) => HomeSheet(child: Builder(builder: builder)),
);

/// The page colour with a hairline and a drag handle, rounded on top.
class HomeSheet extends StatelessWidget {
  const HomeSheet({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final look = HomeLook(context);
    // A Material, not a painted box: rows and list tiles draw their ink on
    // it.
    return Material(
      key: const Key('home-sheet'),
      color: look.page,
      shape: RoundedSuperellipseBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: look.edge),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              key: const Key('home-sheet-handle'),
              margin: const EdgeInsets.symmetric(vertical: 16),
              width: 36,
              height: 4,
              decoration: ShapeDecoration(
                color: look.muted.withValues(alpha: 0.45),
                shape: RoundedSuperellipseBorder(
                  borderRadius: AppRadius.all(2),
                ),
              ),
            ),
          ),
          Flexible(child: child),
        ],
      ),
    );
  }
}

/// Back in a small square, like the home's buttons, and the page's name.
class HomeHeader extends StatelessWidget {
  const HomeHeader({
    super.key,
    required this.look,
    required this.title,
    required this.backKey,
  });

  final HomeLook look;
  final String title;

  /// For tests and the emulator stand, which press back by it.
  final Key backKey;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          IconButton(
            key: backKey,
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () => Navigator.of(context).maybePop(),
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
            icon: GlyphIcon(
              AppGlyphs.backFor(Theme.of(context).platform),
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.title2
                  .of(context)
                  .toBrandHeavy
                  .copyWith(color: look.text),
            ),
          ),
        ],
      ),
    );
  }
}

/// A quiet caption in capitals over a card of rows.
class HomeSection extends StatelessWidget {
  const HomeSection({
    super.key,
    required this.look,
    required this.title,
    required this.children,
  });

  final HomeLook look;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: AppTextStyle.caption1
                .of(context, emphasized: true)
                .toJetBrainsMono
                .copyWith(color: look.muted, letterSpacing: 1.4),
          ),
        ),
        HomeCard(look: look, children: children),
        const SizedBox(height: 20),
      ],
    );
  }
}

/// How much of the subscription's traffic is used: a thin neon line, amber
/// near the end.
class HomeUsageBar extends StatelessWidget {
  const HomeUsageBar({
    super.key,
    required this.usage,
    required this.lit,
    required this.look,
    this.height = 4,
  });

  final double usage;
  final bool lit;
  final HomeLook look;
  final double height;

  @override
  Widget build(BuildContext context) {
    final fill = usage >= 0.9
        ? NeonConnectButton.amber
        : lit
        ? look.accent
        : look.muted;
    return SizedBox(
      height: height,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: look.text.withValues(alpha: 0.08),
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

/// A card that is one row until it is tapped, then folds open to [rows]:
/// what most people never need stays out of the way.
class HomeFoldedCard extends StatefulWidget {
  const HomeFoldedCard({
    super.key,
    required this.look,
    required this.rowKey,
    required this.glyph,
    required this.title,
    this.subtitle,
    required this.rows,
  });

  final HomeLook look;

  /// The heading row's, which is what a tap or a test finds.
  final Key rowKey;
  final Glyph glyph;
  final String title;
  final String? subtitle;

  /// Built only while open.
  final List<Widget> Function() rows;

  @override
  State<HomeFoldedCard> createState() => _HomeFoldedCardState();
}

class _HomeFoldedCardState extends State<HomeFoldedCard> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    return HomeCard(
      look: look,
      children: [
        HomeRow(
          key: widget.rowKey,
          look: look,
          glyph: widget.glyph,
          title: widget.title,
          subtitle: widget.subtitle,
          trailing: AnimatedRotation(
            turns: _open ? 0.5 : 0,
            duration: context.motionDuration(const Duration(milliseconds: 200)),
            child: GlyphIcon(
              AppGlyphs.chevronDown,
              size: 18,
              color: look.muted,
            ),
          ),
          onTap: () => setState(() => _open = !_open),
        ),
        AnimatedSize(
          duration: context.motionDuration(const Duration(milliseconds: 220)),
          alignment: Alignment.topCenter,
          child: _open
              ? Column(
                  children: [
                    Divider(height: 9, color: look.edge),
                    ...widget.rows(),
                  ],
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}
