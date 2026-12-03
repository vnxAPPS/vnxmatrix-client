import 'dart:ui' as ui;

import 'package:fl_clash/ui/brand.dart';
import 'package:fl_clash/ui/cursor.dart';
import 'package:material_ui/material_ui.dart';

/// What the connect button shows.
enum NeonState { off, on, suspended }

/// The vnxMATRIX connect button: the brand's portal mark in a round ring, as
/// in the brand book. Off, the mark is dim silver; on, it turns to the neon
/// mark and the ring glows and slowly breathes; suspended, the silver mark
/// and the ring turn amber. The glow fades in and out instead of switching,
/// and stands still when the system asks for reduced motion. The button is
/// dark on any page, like the app icon.
class NeonConnectButton extends StatefulWidget {
  const NeonConnectButton({
    super.key,
    required this.state,
    required this.label,
    required this.onPressed,
    this.size = 240,
  });

  final NeonState state;

  /// The glow while the connection is suspended.
  static const amber = Color(0xFFFFC857);

  /// The brand's portal mark, lit and dim.
  static const neonMark = AssetImage('assets/images/brand_logo_neon.webp');
  static const silverMark = AssetImage('assets/images/brand_logo_silver.webp');

  /// What the button does now, for screen readers and the tooltip.
  final String label;
  final VoidCallback? onPressed;

  /// The whole box, glow included; the ring is a bit smaller.
  final double size;

  @override
  State<NeonConnectButton> createState() => _NeonConnectButtonState();
}

class _NeonConnectButtonState extends State<NeonConnectButton>
    with TickerProviderStateMixin {
  late final AnimationController _power = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
    value: widget.state == NeonState.off ? 0 : 1,
  );
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  var _pressed = false;
  var _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _syncBreath();
  }

  @override
  void didUpdateWidget(NeonConnectButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      final target = widget.state == NeonState.off ? 0.0 : 1.0;
      if (_still) {
        _power.value = target;
      } else {
        _power.animateTo(target, curve: Curves.easeInOutCubic);
      }
      _syncBreath();
    }
  }

  void _syncBreath() {
    final breathe = !_still && widget.state != NeonState.off;
    if (breathe && !_breath.isAnimating) {
      _breath.repeat(reverse: true);
    } else if (!breathe && _breath.isAnimating) {
      _breath.stop();
    }
  }

  @override
  void dispose() {
    _power.dispose();
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final suspended = widget.state == NeonState.suspended;
    final accent = suspended ? NeonConnectButton.amber : BrandColors.neon;
    final inner = widget.size * NeonPainter.ring * NeonPainter.inner;
    return Tooltip(
      message: widget.label,
      child: Semantics(
        button: true,
        label: widget.label,
        excludeSemantics: true,
        child: AnimatedScale(
          scale: _pressed ? 0.95 : 1,
          duration: const Duration(milliseconds: 120),
          child: Material(
            type: MaterialType.transparency,
            shape: const CircleBorder(),
            clipBehavior: Clip.none,
            child: InkWell(
              key: const Key('neon-connect'),
              customBorder: const CircleBorder(),
              mouseCursor: clickableCursor,
              onTap: widget.onPressed,
              onHighlightChanged: (value) => setState(() => _pressed = value),
              child: RepaintBoundary(
                child: SizedBox.square(
                  dimension: widget.size,
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_power, _breath]),
                    builder: (context, _) {
                      final power = _power.value;
                      final breath = Curves.easeInOut.transform(_breath.value);
                      final glow = power * (0.78 + 0.22 * breath);
                      final lit = suspended ? 0.0 : power;
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          CustomPaint(
                            size: Size.square(widget.size),
                            painter: NeonPainter(
                              power: power,
                              breath: breath,
                              accent: accent,
                            ),
                          ),
                          // The dim silver mark, amber while suspended.
                          if (lit < 1)
                            Transform.translate(
                              offset: Offset(0, -inner * 0.044),
                              child: Opacity(
                                opacity: suspended ? 0.85 : (1 - lit) * 0.38,
                                child: Image(
                                  key: const Key('neon-mark-silver'),
                                  image: NeonConnectButton.silverMark,
                                  width: inner * 0.76,
                                  color: suspended ? accent : null,
                                  colorBlendMode: BlendMode.modulate,
                                  filterQuality: FilterQuality.medium,
                                ),
                              ),
                            ),
                          // The neon mark with its glow.
                          if (lit > 0)
                            Transform.translate(
                              offset: Offset(0, -inner * 0.033),
                              child: Opacity(
                                opacity: lit,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Opacity(
                                      opacity: 0.7 * glow,
                                      child: ImageFiltered(
                                        imageFilter: ui.ImageFilter.blur(
                                          sigmaX: inner * 0.05,
                                          sigmaY: inner * 0.05,
                                          tileMode: TileMode.decal,
                                        ),
                                        // Room for the blur: without it the
                                        // glow is cut at the image's edge.
                                        child: Padding(
                                          padding: EdgeInsets.all(inner * 0.15),
                                          child: Image(
                                            image: NeonConnectButton.neonMark,
                                            width: inner * 0.68,
                                            color: accent,
                                            colorBlendMode: BlendMode.srcIn,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Image(
                                      key: const Key('neon-mark-lit'),
                                      image: NeonConnectButton.neonMark,
                                      width: inner * 0.68,
                                      filterQuality: FilterQuality.medium,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints the ring and the disc of the button. [power] runs 0 (off) to 1
/// (lit), [breath] 0 to 1 is the slow pulse of the lit ring. Outside in: the
/// glow, a faint band, the ring's hairline, the dark gap, and the inner disc
/// with its own hairline. Values follow the brand book's home screen.
class NeonPainter extends CustomPainter {
  NeonPainter({
    required this.power,
    required this.breath,
    required this.accent,
  });

  final double power;
  final double breath;
  final Color accent;

  /// The ring's diameter as a share of the box; the rest is room for glow.
  static const ring = 0.8;

  /// The inner disc's diameter as a share of the ring's.
  static const inner = 0.858;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 * ring;
    final ri = r * inner;
    final glow = power * (0.78 + 0.22 * breath);
    final hairline = (size.shortestSide * 0.005).clamp(1.0, 2.0);
    const quiet = BrandColors.muted;

    Paint line(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = hairline
      ..color = color;

    // Glow around the ring.
    if (power > 0.001) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = accent.withValues(alpha: 0.35 * glow)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.2),
      );
    }
    // A faint band just outside the ring.
    canvas.drawCircle(
      c,
      r * 1.1,
      Paint()
        ..color = Color.lerp(
          quiet.withValues(alpha: 0.03),
          accent.withValues(alpha: 0.05),
          power,
        )!,
    );
    // The ring: the page's black with a hairline.
    canvas.drawCircle(c, r, Paint()..color = BrandColors.voidBlack);
    canvas.drawCircle(
      c,
      r,
      line(
        Color.lerp(
          quiet.withValues(alpha: 0.22),
          accent.withValues(alpha: 0.45),
          power,
        )!,
      ),
    );

    // The inner disc, dark; lit, a glow rises from its middle.
    canvas.drawCircle(
      c,
      ri,
      Paint()
        ..shader = ui.Gradient.radial(
          c.translate(0, -ri * 0.3),
          ri * 1.64,
          const [Color(0xFF0F1D19), Color(0xFF050B09)],
          const [0, 0.75],
        ),
    );
    if (power > 0.001) {
      canvas.drawCircle(
        c,
        ri,
        Paint()
          ..shader = ui.Gradient.radial(
            c.translate(0, -ri * 0.16),
            ri * 1.53,
            [
              accent.withValues(alpha: 0.22 * power * (0.85 + 0.15 * breath)),
              const Color(0xFF06130F).withValues(alpha: power),
            ],
            const [0, 0.72],
          ),
      );
    }
    canvas.drawCircle(
      c,
      ri,
      line(
        Color.lerp(
          quiet.withValues(alpha: 0.18),
          accent.withValues(alpha: 0.5),
          power,
        )!,
      ),
    );
  }

  @override
  bool shouldRepaint(NeonPainter old) =>
      old.power != power || old.breath != breath || old.accent != accent;
}
