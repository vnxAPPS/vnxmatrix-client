import 'dart:async';
import 'dart:ui' as ui;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/profiles/add.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'look.dart';
import 'neon_button.dart';

/// The first screen, while there is no subscription yet: the brand's mark
/// and name, a line on what the network is for, and the two ways in: a key
/// from the Telegram bot, which hands new people a trial at once, or a key
/// the person already has.
class VnxWelcome extends StatelessWidget {
  const VnxWelcome({super.key, this.minHeight = 0});

  /// The height to fill: the mark and the name stay on top, the words and
  /// buttons go to the bottom, as in the brand book.
  final double minHeight;

  static Future<void> openBot() =>
      launchUrl(Uri.parse(gatewayBotUrl), mode: LaunchMode.externalApplication);

  /// [text] with its part [accent] in [style]; all of it plain when the
  /// translation does not contain the part.
  static TextSpan _accented(String text, String accent, TextStyle style) {
    final start = text.indexOf(accent);
    if (accent.isEmpty || start < 0) {
      return TextSpan(text: text);
    }
    return TextSpan(
      children: [
        TextSpan(text: text.substring(0, start)),
        TextSpan(text: accent, style: style),
        TextSpan(text: text.substring(start + accent.length)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final look = HomeLook(context);
    final headline = AppTextStyle.custom(
      context,
      size: 32,
      leading: 35,
      weight: FontWeight.w800,
    ).toBrand.copyWith(color: look.text, letterSpacing: -0.8);
    // A short screen, such as a small phone: a smaller mark and tighter
    // gaps, so the buttons fit without scrolling.
    final compact = minHeight < 640;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            children: [
              SizedBox(height: compact ? 8 : 32),
              _GlowingMark(width: compact ? 96 : 140),
              SizedBox(height: compact ? 14 : 24),
              BrandWordmark(style: AppTextStyle.title1.of(context)),
              SizedBox(height: compact ? 24 : 40),
            ],
          ),
          Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(
                    borderRadius: AppRadius.full,
                    side: BorderSide(color: look.accent.withValues(alpha: 0.3)),
                  ),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    appLocalizations.welcomeTagline,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: AppTextStyle.caption2
                        .of(context, emphasized: true)
                        .toJetBrainsMono
                        .copyWith(
                          color: look.dark
                              ? const Color(0xFFBFE9DA)
                              : look.muted,
                          letterSpacing: 2,
                        ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text.rich(
                _accented(
                  appLocalizations.welcomeTitle,
                  appLocalizations.welcomeTitleAccent,
                  TextStyle(color: look.accent),
                ),
                key: const Key('welcome-title'),
                textAlign: TextAlign.center,
                style: headline,
              ),
              const SizedBox(height: 14),
              Text(
                appLocalizations.welcomeBody,
                textAlign: TextAlign.center,
                style: AppTextStyle.subheadline
                    .of(context)
                    .toBrandMedium
                    .copyWith(
                      color: look.dark ? const Color(0xFFA2BDB2) : look.muted,
                      height: 1.5,
                    ),
              ),
              const SizedBox(height: 24),
              // A soft neon glow under the button, as in the brand book.
              DecoratedBox(
                decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(
                    borderRadius: AppRadius.all(18),
                  ),
                  shadows: [
                    BoxShadow(
                      color: BrandColors.neon.withValues(alpha: 0.3),
                      offset: const Offset(0, 8),
                      blurRadius: 30,
                    ),
                  ],
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 58,
                  child: FilledButton(
                    key: const Key('welcome-telegram'),
                    onPressed: () => unawaited(openBot()),
                    style: FilledButton.styleFrom(
                      backgroundColor: BrandColors.neon,
                      foregroundColor: BrandColors.onNeon,
                      elevation: 0,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: AppRadius.all(18),
                      ),
                      textStyle: AppTextStyle.headline.of(context).toBrandHeavy,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const CustomPaint(
                          size: Size.square(22),
                          painter: _TelegramMarkPainter(),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            appLocalizations.welcomeTelegram,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              AddProfileMenu(
                builder: (open) => SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: OutlinedButton.icon(
                    key: const Key('welcome-have-key'),
                    onPressed: open,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: look.accent,
                      backgroundColor: look.dark
                          ? BrandColors.surface.withValues(alpha: 0.8)
                          : look.card,
                      side: BorderSide(
                        color: look.accent.withValues(alpha: 0.3),
                      ),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: AppRadius.all(18),
                      ),
                      textStyle: AppTextStyle.subheadline
                          .of(context)
                          .toBrandBold,
                    ),
                    icon: const GlyphIcon(AppGlyphs.qrCode, size: 18),
                    label: Text(
                      appLocalizations.welcomeHaveKey,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The neon mark with its glow, for the welcome screen.
class _GlowingMark extends StatelessWidget {
  const _GlowingMark({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Opacity(
          opacity: 0.45,
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(
              sigmaX: width * 0.1,
              sigmaY: width * 0.1,
              tileMode: TileMode.decal,
            ),
            child: Padding(
              padding: EdgeInsets.all(width * 0.3),
              child: Image(
                image: NeonConnectButton.neonMark,
                width: width,
                color: BrandColors.matrix,
                colorBlendMode: BlendMode.srcIn,
              ),
            ),
          ),
        ),
        Image(
          image: NeonConnectButton.neonMark,
          width: width,
          filterQuality: FilterQuality.medium,
          semanticLabel: appName,
        ),
      ],
    );
  }
}

/// Telegram's paper plane in a dark disc, as on the brand book's button.
class _TelegramMarkPainter extends CustomPainter {
  const _TelegramMarkPainter();

  static const _plane = GlyphPath(
    'M5.4 11.7 16.8 7.3c.5-.2 1 .1.8.9l-1.9 9c-.1.6-.5.8-1.1.5'
    'l-2.9-2.2-1.4 1.4c-.2.2-.3.3-.6.3l.2-3 5.5-5c.2-.2 0-.3-.3-.1'
    'l-6.8 4.3-2.9-.9c-.6-.2-.6-.6.1-.9Z',
  );

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 24;
    canvas.save();
    canvas.scale(scale);
    canvas.drawCircle(
      const Offset(12, 12),
      12,
      Paint()..color = BrandColors.onNeon,
    );
    canvas.drawPath(_plane.path, Paint()..color = BrandColors.neon);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TelegramMarkPainter old) => false;
}
