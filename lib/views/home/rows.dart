import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'look.dart';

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
