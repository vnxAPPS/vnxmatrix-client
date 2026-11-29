import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Falling columns of glyphs behind the top of the home: the network's
/// signature. While connected ([power] 1) the columns fall; disconnected
/// ([power] 0) they stand still and dim, so the screen does no work while
/// nothing happens. The glyphs fade out towards the bottom of the box, and
/// stand still when the system asks for reduced motion.
class MatrixRain extends StatefulWidget {
  const MatrixRain({
    super.key,
    required this.power,
    required this.color,
    required this.style,
    this.opacity = 1,
    this.cell = 18,
  });

  /// 0 still and dim, 1 falling and bright; values between fade the glow.
  final double power;
  final Color color;

  /// The glyphs' text style; its colour is replaced.
  final TextStyle style;

  /// Scales every glyph's alpha: lighter on a light page.
  final double opacity;

  /// Width and height of one glyph cell, in logical pixels.
  final double cell;

  /// A frame advances every [step].
  static const step = Duration(milliseconds: 80);

  @override
  State<MatrixRain> createState() => _MatrixRainState();
}

class _MatrixRainState extends State<MatrixRain>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _frame = ValueNotifier<int>(_restingFrame);
  final _glyphs = _GlyphCache();
  var _startFrame = _restingFrame;
  var _still = false;

  /// A still frame in which every column already shows its tail.
  static const _restingFrame = 600;

  bool get _falling => widget.power > 0.001 && !_still;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _sync();
  }

  @override
  void didUpdateWidget(MatrixRain oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.style != widget.style) {
      _glyphs.clear();
    }
    _sync();
  }

  void _sync() {
    if (_falling && !_ticker.isActive) {
      _startFrame = _frame.value;
      _ticker.start();
    } else if (!_falling && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _tick(Duration elapsed) {
    final frame =
        _startFrame + elapsed.inMicroseconds ~/ MatrixRain.step.inMicroseconds;
    if (frame != _frame.value) {
      _frame.value = frame;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    _glyphs.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: MatrixRainPainter(
              frame: _frame,
              power: widget.power,
              color: widget.color,
              opacity: widget.opacity,
              cell: widget.cell,
              glyphFor: (glyph, level) =>
                  _glyphs.of(glyph, level, widget.style, widget.color),
            ),
          ),
        ),
      ),
    );
  }
}

/// Glyphs laid out once per alpha level: the rain repaints a dozen times a
/// second, and laying out a few hundred glyphs each time would cost more than
/// drawing them.
class _GlyphCache {
  final _painters = <int, TextPainter>{};
  Color? _color;

  static const levels = 8;

  TextPainter of(int glyph, int level, TextStyle style, Color color) {
    if (color != _color) {
      clear();
      _color = color;
    }
    return _painters.putIfAbsent(glyph * levels + level, () {
      final alpha = level == levels - 1 ? 0.85 : (level + 1) / levels;
      // The brightest level is the head of a column: nearly white.
      final tint = level == levels - 1
          ? Color.lerp(color, Colors.white, 0.65)!
          : color;
      return TextPainter(
        text: TextSpan(
          text: MatrixRainPainter.glyphs[glyph],
          style: style.copyWith(color: tint.withValues(alpha: alpha)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    });
  }

  void clear() {
    for (final painter in _painters.values) {
      painter.dispose();
    }
    _painters.clear();
  }
}

class MatrixRainPainter extends CustomPainter {
  MatrixRainPainter({
    required this.frame,
    required this.power,
    required this.color,
    required this.opacity,
    required this.cell,
    required this.glyphFor,
  }) : super(repaint: frame);

  final ValueListenable<int> frame;
  final double power;
  final Color color;
  final double opacity;
  final double cell;
  final TextPainter Function(int glyph, int level) glyphFor;

  /// Half-width katakana, digits and a few signs, as on the screens the
  /// network is named after.
  static final glyphs = [
    for (var code = 0xFF66; code <= 0xFF9D; code++) String.fromCharCode(code),
    ...'0123456789'.split(''),
    ...':=+*<>|'.split(''),
  ];

  /// One column: how fast it falls, how long its tail is, where it starts.
  static ({int period, int length, int phase}) column(int index) {
    final random = math.Random(index * 7919 + 17);
    return (
      period: 1 + random.nextInt(3),
      length: 6 + random.nextInt(11),
      phase: random.nextInt(97),
    );
  }

  /// The glyph in a cell; it changes now and then while the column falls.
  static int glyphAt(int column, int row, int frame) {
    final flicker = frame ~/ (7 + column % 5);
    var hash = column * 73856093 ^ row * 19349663 ^ flicker * 83492791;
    hash = (hash ^ (hash >> 13)) & 0x7fffffff;
    return hash % glyphs.length;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || opacity <= 0) {
      return;
    }
    final columns = (size.width / cell).ceil();
    final rows = (size.height / cell).ceil();
    final now = frame.value;
    // Dim and still when off, brighter when lit.
    final strength = (0.25 + 0.45 * power) * opacity;
    const levels = _GlyphCache.levels;
    for (var c = 0; c < columns; c++) {
      final (:period, :length, :phase) = column(c);
      final span = rows + length + 6;
      final head = (now ~/ period + phase) % span;
      for (var d = 0; d < length; d++) {
        final row = head - d;
        if (row < 0 || row >= rows) {
          continue;
        }
        final y = row * cell;
        final fade = 1 - y / size.height;
        final tail = d == 0 ? 1.0 : (1 - d / length) * 0.75;
        final alpha = tail * fade * strength;
        if (alpha < 0.04) {
          continue;
        }
        final level = d == 0 && power > 0.5
            ? levels - 1
            : (alpha * (levels - 1)).floor().clamp(0, levels - 2);
        final painter = glyphFor(glyphAt(c, row, now), level);
        painter.paint(
          canvas,
          Offset(
            c * cell + (cell - painter.width) / 2,
            y + (cell - painter.height) / 2,
          ),
        );
      }
    }
  }

  @override
  bool shouldRepaint(MatrixRainPainter old) =>
      old.power != power ||
      old.color != color ||
      old.opacity != opacity ||
      old.cell != cell ||
      old.frame != frame;
}
