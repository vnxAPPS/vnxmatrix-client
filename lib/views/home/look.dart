import 'package:fl_clash/ui/brand.dart';
import 'package:fl_clash/ui/surface.dart';
import 'package:material_ui/material_ui.dart';

/// The home's colours. On a dark page they are the brand book's own: the
/// void black page, surface cards with a neon hairline, neon accents. On a
/// light page the home keeps the theme's colours and a deeper green, so the
/// accents stay readable.
class HomeLook {
  HomeLook(BuildContext context)
    : dark = Theme.of(context).brightness == Brightness.dark,
      _colorScheme = Theme.of(context).colorScheme;

  final bool dark;
  final ColorScheme _colorScheme;

  Color get page =>
      dark ? BrandColors.voidBlack : SurfaceLevel.page.colorOf(_colorScheme);

  Color get card => dark
      ? BrandColors.surface.withValues(alpha: 0.88)
      : SurfaceLevel.card.colorOf(_colorScheme);

  /// Hairlines around cards and buttons.
  Color get edge => dark
      ? BrandColors.neon.withValues(alpha: 0.18)
      : _colorScheme.outlineVariant.withValues(alpha: 0.7);

  /// What is on, selected or measured.
  Color get accent => dark ? BrandColors.neon : BrandColors.matrixOnLight;

  Color get text => dark ? BrandColors.text : _colorScheme.onSurface;

  Color get muted => dark ? BrandColors.muted : _colorScheme.onSurfaceVariant;

  /// Icons on the small square buttons.
  Color get icon => dark ? BrandColors.mist : _colorScheme.onSurface;

  /// Unprotected.
  Color get warning => dark ? BrandColors.ember : const Color(0xFFC46A1C);

  /// The falling glyphs, off and lit.
  Color rain(double power) => dark
      ? Color.lerp(const Color(0xFF2C5A4B), const Color(0xFF17C58E), power)!
      : Color.lerp(
          _colorScheme.onSurfaceVariant,
          BrandColors.matrixOnLight,
          power,
        )!;

  double get rainOpacity => dark ? 1.3 : 0.55;
}
