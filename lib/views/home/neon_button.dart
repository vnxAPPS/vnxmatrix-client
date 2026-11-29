import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/cursor.dart';
import 'package:material_ui/material_ui.dart';

/// What the connect button shows.
enum NeonState { off, on, suspended }

/// The vnxMATRIX connect button: the network's triangle inside a perfect
/// circle. Off, the triangle is a faint outline; on, it lights up as a mint
/// neon tube that slowly breathes; suspended, it glows amber. The glow fades
/// in and out instead of switching, and stands still when the system asks for
/// reduced motion.
class NeonConnectButton extends StatefulWidget {
  const NeonConnectButton({
    super.key,
    required this.state,
    required this.label,
    required this.onPressed,
    this.size = 240,
  });

  final NeonState state;

  /// What the button does now, for screen readers and the tooltip.
  final String label;
  final VoidCallback? onPressed;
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
    final colorScheme = Theme.of(context).colorScheme;
    final neon = widget.state == NeonState.suspended
        ? const Color(0xFFFFC857)
        : const Color(defaultPrimaryColor);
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
                child: AnimatedBuilder(
                  animation: Listenable.merge([_power, _breath]),
                  builder: (context, _) => CustomPaint(
                    size: Size.square(widget.size),
                    painter: NeonPainter(
                      power: _power.value,
                      breath: Curves.easeInOut.transform(_breath.value),
                      neon: neon,
                      dim: colorScheme.onSurfaceVariant,
                      surface: colorScheme.surfaceContainerHigh,
                      ring: colorScheme.outlineVariant,
                    ),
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

/// Paints the button. [power] runs 0 (off) to 1 (lit), [breath] 0 to 1 is
/// the slow pulse of the lit tube.
class NeonPainter extends CustomPainter {
  NeonPainter({
    required this.power,
    required this.breath,
    required this.neon,
    required this.dim,
    required this.surface,
    required this.ring,
  });

  final double power;
  final double breath;
  final Color neon;
  final Color dim;
  final Color surface;
  final Color ring;

  /// The triangle of the logo, centered on its centroid in a circle of [r].
  static Path triangle(Offset c, double r) {
    final side = r * 1.18;
    final h = side * math.sqrt(3) / 2;
    return Path()
      ..moveTo(c.dx, c.dy - h * 2 / 3)
      ..lineTo(c.dx + side / 2, c.dy + h / 3)
      ..lineTo(c.dx - side / 2, c.dy + h / 3)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    // Room around the disc for the glow.
    final r = size.shortestSide / 2 * 0.86;
    final glow = power * (0.78 + 0.22 * breath);

    // Halo around the disc.
    if (power > 0.001) {
      canvas.drawCircle(
        c,
        r * 1.04,
        Paint()
          ..color = neon.withValues(alpha: 0.32 * glow)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.12),
      );
    }

    // The disc: a soft dome, lighter at the top.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = ui.Gradient.radial(c.translate(0, -r * 0.35), r * 1.3, [
          Color.lerp(surface, Colors.white, 0.06)!,
          Color.lerp(surface, Colors.black, 0.25)!,
        ]),
    );
    // Light falling on the inside of the disc from the tube.
    if (power > 0.001) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = ui.Gradient.radial(c, r, [
            neon.withValues(alpha: 0.16 * glow),
            neon.withValues(alpha: 0),
          ]),
      );
    }
    // Rim.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.025
        ..color = Color.lerp(
          ring.withValues(alpha: 0.6),
          neon.withValues(alpha: 0.85),
          power,
        )!,
    );

    final tri = triangle(c, r);
    final width = r * 0.1;
    Paint stroke(double w, Color color, [double blur = 0]) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = color;
      if (blur > 0) paint.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
      return paint;
    }

    // Neon: wide soft glow, a tighter one, the tube, its hot core.
    if (power > 0.001) {
      canvas.drawPath(
        tri,
        stroke(width * 2.6, neon.withValues(alpha: 0.35 * glow), r * 0.16),
      );
      canvas.drawPath(
        tri,
        stroke(width * 1.5, neon.withValues(alpha: 0.6 * glow), r * 0.05),
      );
    }
    canvas.drawPath(
      tri,
      stroke(width, Color.lerp(dim.withValues(alpha: 0.38), neon, power)!),
    );
    if (power > 0.001) {
      canvas.drawPath(
        tri,
        stroke(
          width * 0.34,
          Color.lerp(neon, Colors.white, 0.55)!.withValues(alpha: power),
        ),
      );
    }
  }

  @override
  bool shouldRepaint(NeonPainter old) =>
      old.power != power ||
      old.breath != breath ||
      old.neon != neon ||
      old.dim != dim ||
      old.surface != surface ||
      old.ring != ring;
}
